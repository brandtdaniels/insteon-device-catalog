import CatalogJSON

/// What a profile's record of command support is held to.
///
/// A record is one firmware version's results from one device. It gives every item of the command
/// set that version uses exactly one result, so a test can't be recorded in part, and it names one
/// version, so nothing is carried from one firmware to another.
enum SupportRules {
  /// The reads any device may be asked, each with the command that asks, so a command set that
  /// lists one itself doesn't have it twice.
  static let standardReads: [(name: String, command1: String, command2: String)] = [
    ("read/engineVersion", "0x0D", "0x00"),
    ("read/idRequest", "0x10", "0x00"),
    ("read/productData", "0x03", "0x00"),
    ("read/ping", "0x0F", "0x00"),
    ("read/status", "0x19", "0x00"),
    ("read/allLinkDatabase", "0x2F", "0x00"),
  ]

  static func problems(for profile: JSONValue, commandSets: [String: JSONValue]) -> [String] {
    var problems: [String] = []
    var recorded: Set<String> = []
    let identities = Set(profile.list("identities").map { "\($0.text("category") ?? "")/\($0.text("subcategory") ?? "")" })

    for record in profile.list("commandSupport") {
      let identity = "\(record.text("category") ?? "")/\(record.text("subcategory") ?? "")"
      let firmware = record.text("firmware") ?? ""
      let label = "the command support of \(identity) firmware \(firmware)"

      guard identities.contains(identity) else {
        problems.append("\(label) names an identity the product doesn't report")
        continue
      }

      let version = hexValue(firmware)
      let covered = profile.list("identities").contains { entry in
        let range = ProfileRules.firmwareRange(entry)

        return "\(entry.text("category") ?? "")/\(entry.text("subcategory") ?? "")" == identity && (range.0...range.1).contains(version)
      }

      guard covered else {
        problems.append("\(label) names a firmware version the product's identity doesn't cover")
        continue
      }

      // A version no entry selects would be checked against the reads alone.
      let entries = profile.list("commandSets").filter { "\($0.text("category") ?? "")/\($0.text("subcategory") ?? "")" == identity }

      if !entries.isEmpty && !entries.contains(where: { ProfileRules.selectedFirmware($0["firmware"]).contains(version) }) {
        problems.append("\(label) has no command set for that version: give the profile's commandSets entry first")
        continue
      }

      if !recorded.insert("\(identity)/\(firmware)").inserted {
        problems.append("\(label) is given twice")
      }

      let expected = items(of: record, in: profile, commandSets: commandSets)
      var given: [String] = record.list("supported").compactMap(\.string)
      given += record.list("notSupported").compactMap { $0.text("item") }
      given += record.list("notTested").compactMap { $0.text("item") }

      var seen: Set<String> = []

      for item in given {
        if !seen.insert(item).inserted {
          problems.append("\(label) gives \(item) more than one result")
        } else if !expected.contains(item) {
          problems.append("\(label) gives a result for \(item), which the command set doesn't have")
        }
      }

      for item in expected where !seen.contains(item) {
        problems.append("\(label) has no result for \(item): give it as supported, notSupported or notTested")
      }
    }

    return problems
  }

  /// Everything a test of one identity and firmware version covers, in the command set's order.
  static func items(of record: JSONValue, in profile: JSONValue, commandSets: [String: JSONValue]) -> [String] {
    let category = record.text("category") ?? ""
    let version = hexValue(record.text("firmware") ?? "")

    let entry = profile.list("commandSets").first { entry in
      entry.text("category") == category && entry.text("subcategory") == record.text("subcategory")
        && ProfileRules.selectedFirmware(entry["firmware"]).contains(version)
    }
    let own = entry.flatMap { commandSets[$0.text("commandSet") ?? ""] }
    // A device with no command set is controlled with its category's fallback, if any.
    let commandSet = own ?? commandSets.values.first { $0["categoryFallback"]?.text("category") == category }

    let standard = commandSet?.list("standardCommands") ?? []
    var items = standardReads.filter { read in
      !standard.contains { command in
        // A command with neither a cmd2 nor a parameter sends cmd2 0x00.
        let command2 = command.text("command2") ?? (command.has("parameter") ? nil : "0x00")

        return command.text("command1") == read.command1 && command2 == read.command2
      }
    }.map(\.name)

    guard let own else {
      return items + standard.map { "command/\($0.text("name") ?? "")" }
    }

    func names(_ values: [JSONValue], as section: String) -> [String] {
      values.map { "\(section)/\($0.text("name") ?? "")" }
    }

    let settings = own["extendedSettings"]
    let values = settings?.list("values") ?? []
    let valueNames = Set(values.compactMap { $0.text("name") })
    // A write of a value the extended Get doesn't return has no value item to stand for it.
    let writes = (settings?.list("writes") ?? []).filter { write in
      write.list("bytes").contains { byte in byte.text("value").map { !valueNames.contains($0) } ?? false }
    }

    items += names(own.list("operatingFlags"), as: "flag")
    items += names(own.list("readings"), as: "reading")
    items += names(values, as: "value")
    items += names(writes, as: "write")
    items += names(own.list("flagCommands"), as: "flagCommand")
    items += names(standard, as: "command")
    items += names(own.list("extendedCommands"), as: "extended")
    items += names(own.list("serialCommands"), as: "serial")

    return items
  }
}
