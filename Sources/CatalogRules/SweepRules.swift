import CatalogJSON

/// The sweep of a device: every value of a fixed space of messages, sent or skipped for a reason.
///
/// The space is `testing/command-space.json`, the same for every device, so it doesn't depend on
/// what the catalog already lists. `testing/skip.json` gives each value a sweep never sends, with
/// why. A sweep's results are one file for each model, identity and firmware version.
public enum SweepRules {
  /// The command sets that `testing/loud.json` lists among those of the profile a sweep names, and
  /// of every profile with the identity the device is held to, so that a wrong model name doesn't
  /// let a sweep make noise: devices a sweep runs on only once the owner has agreed.
  public static func loudCommandSets(
    _ profile: JSONValue, among profiles: [JSONValue], category: String, subcategory: String, loud: JSONValue
  ) -> [String] {
    guard case .array(let listed) = loud else { return [] }

    let names = Set(listed.compactMap(\.string))
    let alike = profiles.filter { other in
      guard case .array(let identities)? = other["identities"] else { return false }
      // However the options spell a byte, such as 0x7d for 0x7D.
      return identities.contains {
        $0["category"]?.string?.lowercased() == category.lowercased() && $0["subcategory"]?.string?.lowercased() == subcategory.lowercased()
      }
    }
    let used = ([profile] + alike).flatMap { each -> [String] in
      guard case .array(let uses)? = each["commandSets"] else { return [] }
      return uses.compactMap { $0["commandSet"]?.string }
    }

    return Set(used.filter(names.contains)).sorted()
  }

  /// What is wrong with the list of loud command sets. A list that names none that exists would
  /// let every sweep run.
  public static func loudProblems(_ loud: JSONValue, commandSets: [String: JSONValue]) -> [String] {
    guard case .array(let listed) = loud else { return ["isn't a list of command sets"] }

    return listed.compactMap { entry in
      guard let name = entry.string else { return "holds something that isn't a command set's name" }
      return commandSets[name] == nil ? "names \(name), which is no command set" : nil
    }
  }

  /// Support records made before sweeps existed, as `model category subcategory firmware`.
  ///
  /// The list only shrinks: a record on it that has a sweep, or is gone, is a problem.
  public static let recordedBeforeSweeps: Set<String> = [
    "2635-222 0x02 0x37 0x46",
  ]

  /// One value of the space: the message a sweep sends for it.
  public struct Item: Equatable, Sendable {
    public let name: String
    public let command1: String
    public let command2: String
    /// D1 onward of an extended message, or `nil` for a standard one.
    public let data: [String]?
    /// Whether the item is a Set Operating Flags, which an i2CS device takes only extended.
    public let setsFlags: Bool
  }

  /// Every value of the space, in the order a sweep sends them.
  public static func items(of space: JSONValue) -> [Item] {
    func bytes(_ key: String) -> [String] {
      guard let range = space[key], let first = range.text("first"), let last = range.text("last") else { return [] }

      return stride(from: hexValue(first), through: hexValue(last), by: 1).map(byteText)
    }

    var items = bytes("standard").map { Item(name: "standard/\($0)", command1: $0, command2: "0x00", data: nil, setsFlags: false) }
    items += bytes("getFlags").map { Item(name: "getFlags/\($0)", command1: "0x1F", command2: $0, data: nil, setsFlags: false) }
    items += bytes("setFlags").map { Item(name: "setFlags/\($0)", command1: "0x20", command2: $0, data: nil, setsFlags: true) }
    items += space.list("extended").map { form in
      Item(
        name: "extended/\(form.text("name") ?? "")", command1: form.text("command1") ?? "",
        command2: form.text("command2") ?? "", data: form.list("data").compactMap(\.string), setsFlags: false)
    }

    return items
  }

  /// The values a skip list names.
  public static func skipped(by skip: JSONValue) -> Set<String> {
    Set(skip.elements.compactMap { $0.text("item") })
  }

  /// What a skip list gets wrong: a value outside the space, given twice or without a reason.
  public static func skipProblems(_ skip: JSONValue, space: JSONValue) -> [String] {
    let names = Set(items(of: space).map(\.name))
    var seen: Set<String> = []
    var problems: [String] = []

    for entry in skip.elements {
      let item = entry.text("item") ?? ""

      if !names.contains(item) { problems.append("skips \(item), which isn't in the command space") }
      if !seen.insert(item).inserted { problems.append("skips \(item) twice") }
      if (entry.text("reason") ?? "").isEmpty { problems.append("skips \(item) without a reason") }
    }

    return problems
  }

  /// The result of one `insteon device ADDRESS send`, or `nil` when it gives none: the run
  /// stops there rather than record a failure of the sender as the device's answer.
  public static func result(status: Int32, output: String) -> String? {
    if let match = output.firstMatch(of: #/NAK: .*\(cmd2 0x([0-9A-Fa-f]{2})\)/#) {
      return "nak 0x\(match.1.uppercased())"
    }

    if status == 0 && output.split(whereSeparator: \.isNewline).contains(where: { $0.hasPrefix("ACK:") }) { return "ack" }

    // Only the device's silence: a modem or Hub that doesn't answer stops the run.
    if output.contains(#/Device \S+ didn't answer/#) { return "silent" }

    let refusals = ["never sends", "never writes", "doesn't send", "pass --force"]

    return refusals.contains { output.contains($0) } ? "refused" : nil
  }

  /// Whether the identity `insteon device ADDRESS id --json` printed is the one given.
  public static func identifies(_ output: String, category: String, subcategory: String, firmware: String) -> Bool {
    guard let start = output.firstIndex(of: "{"), let end = output.lastIndex(of: "}"), start < end,
      let identity = try? JSONParser.parse([UInt8](output[start...end].utf8))
    else { return false }

    return [("category", category), ("subcategory", subcategory), ("firmwareVersion", firmware)].allSatisfy { key, value in
      identity.text(key)?.lowercased() == value.lowercased()
    }
  }

  /// Whether a device takes Set Operating Flags only as an extended message, as an i2CS device
  /// does, by the engine its profile gives the identity and firmware version.
  public static func takesExtendedFlags(_ profile: JSONValue, category: String, subcategory: String, firmware: String) -> Bool {
    profile.list("engines").contains { entry in
      entry.text("engine") == "i2cs" && entry.text("category") == category && entry.text("subcategory") == subcategory
        && ProfileRules.selectedFirmware(entry["firmware"]).contains(hexValue(firmware))
    }
  }

  /// What a space and its skip list lack: an empty kind of value, or a value some command set
  /// calls destructive, or never sends, that a sweep would send.
  public static func coverageProblems(space: JSONValue, skip: JSONValue, commandSets: [String: JSONValue]) -> [String] {
    let items = items(of: space)
    var problems: [String] = []

    for kind in ["standard", "getFlags", "setFlags", "extended"] where !items.contains(where: { $0.name.hasPrefix("\(kind)/") }) {
      problems.append("testing/command-space.json: has no \(kind) values")
    }

    var dangerous: Set<String> = []

    for set in commandSets.values {
      for (key, kind) in [("standardCommands", "standard"), ("flagCommands", "setFlags")] {
        for command in set.list(key) where command.text("effect") == "destructive" || command.text("guard") == "never" {
          let command1 = command.text("command1") ?? ""
          let command2 = command.text("command2") ?? "0x00"

          if kind == "setFlags" {
            dangerous.insert("setFlags/\(command2)")
          } else if command2 == "0x00" {
            dangerous.insert("standard/\(command1)")
          }
        }
      }
    }

    let sent = Set(items.map(\.name)).subtracting(skipped(by: skip))

    for item in dangerous.intersection(sent).sorted() {
      problems.append("testing/skip.json: doesn't skip \(item), which a command set calls destructive")
    }

    return problems
  }

  /// The list of settings in what `insteon device ADDRESS settings --advanced --json` printed,
  /// without the notes around it, which name the device's address.
  public static func settingsList(_ output: String) -> String? {
    // Notes come on the same stream, so the list starts at the first line that opens one.
    let lines = output.split(separator: "\n", omittingEmptySubsequences: false)

    guard let first = lines.firstIndex(where: { $0.hasPrefix("[") }), let last = lines.lastIndex(where: { $0.hasSuffix("]") }),
      first <= last
    else { return nil }

    let list = lines[first...last].joined(separator: "\n")

    return (try? JSONParser.parse([UInt8](list.utf8))) == nil ? nil : list
  }

  /// The writable settings that `after` doesn't show as `before` did, one it can no longer read
  /// included, each with the value `insteon device ADDRESS set` takes to write it back.
  public static func changedSettings(before: String, after: String) -> [(name: String, button: Int?, value: String)]? {
    guard let before = writableSettings(before), let after = writableSettings(after) else { return nil }

    return before.compactMap { setting in
      guard let value = setting.value,
        !after.contains(where: { $0.name == setting.name && $0.button == setting.button && $0.value == value })
      else { return nil }

      return (setting.name, setting.button, written(value))
    }
  }

  /// A shown value as `set` reads it: it shows a mask of buttons in words that it doesn't take.
  private static func written(_ shown: String) -> String {
    if shown == "no buttons" { return "none" }

    guard let match = shown.wholeMatch(of: #/buttons? ([0-9, ]+)/#) else { return shown }

    return String(match.1.filter { $0 != " " })
  }

  private static func writableSettings(_ output: String) -> [(name: String, button: Int?, value: String?)]? {
    guard let text = settingsList(output), let list = try? JSONParser.parse([UInt8](text.utf8)) else { return nil }

    return list.elements.compactMap { line in
      guard line["isWritable"] == .bool(true), let name = line.text("name") else { return nil }

      return (name, line.number("button"), line.text("value"))
    }
  }

  /// Whether text is a result a sweep records. It can't hold an address or anything else.
  private static func isResult(_ text: String) -> Bool {
    text == "ack" || text == "silent" || text == "refused" || text.wholeMatch(of: #/nak 0x[0-9A-F]{2}/#) != nil
  }

  /// What one sweep file gets wrong.
  ///
  /// `refused` is a result only for a value the device's own command set guards or calls
  /// destructive, since the sender then won't send it: the catalog's guard is the reason.
  public static func sweepProblems(
    _ sweep: JSONValue, space: JSONValue, skip: JSONValue, profile: JSONValue, commandSets: [String: JSONValue]
  ) -> [String] {
    let items = items(of: space)
    let results = Dictionary(
      (sweep["results"]?.members ?? []).map { ($0.key, $0.value.string ?? "") }, uniquingKeysWith: { first, _ in first })
    let skipped = skipped(by: skip)
    let guarded = guardedItems(items, for: sweep, profile: profile, commandSets: commandSets)
    let names = Set(items.map(\.name))
    var problems: [String] = []

    for (item, result) in results.sorted(by: { $0.key < $1.key }) {
      if !names.contains(item) {
        problems.append("gives a result for \(item), which isn't in the command space")
      } else if !isResult(result) {
        problems.append("gives \(item) a result that isn't ack, nak 0xNN, silent or refused")
      } else if result == "refused" && !guarded.contains(item) {
        problems.append("gives \(item) as refused, but no guard of its command set covers it: test it or skip it")
      }
    }

    let missing = items.map(\.name).filter { results[$0] == nil && !skipped.contains($0) }

    if let first = missing.first {
      problems.append("has \(missing.count) values neither tested nor skipped, from \(first)")
    }

    return problems
  }

  private static func guardedItems(
    _ items: [Item], for sweep: JSONValue, profile: JSONValue, commandSets: [String: JSONValue]
  ) -> Set<String> {
    let version = hexValue(sweep.text("firmware") ?? "")
    let entry = profile.list("commandSets").first { entry in
      entry.text("category") == sweep.text("category") && entry.text("subcategory") == sweep.text("subcategory")
        && ProfileRules.selectedFirmware(entry["firmware"]).contains(version)
    }

    guard let set = commandSets[entry?.text("commandSet") ?? ""] else { return [] }

    var flags: Set<String> = []

    for flag in set.list("operatingFlags") where flag.has("guard") || flag.has("writeGuard") {
      flags.formUnion([flag.text("on"), flag.text("off")].compactMap { $0 })
    }

    func isHeld(_ command: JSONValue) -> Bool {
      command.has("guard") || command.text("effect") == "destructive"
    }

    flags.formUnion(set.list("flagCommands").filter(isHeld).compactMap { $0.text("command2") })
    let commands = Set(set.list("standardCommands").filter(isHeld).compactMap { $0.text("command1") })

    return Set(
      items.filter { item in
        item.setsFlags ? flags.contains(item.command2) : item.data == nil && commands.contains(item.command1)
      }.map(\.name))
  }

  private static func byteText(_ value: Int) -> String {
    let digits = String(value, radix: 16, uppercase: true)

    return "0x" + (digits.count < 2 ? "0" : "") + digits
  }
}
