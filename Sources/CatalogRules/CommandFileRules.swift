import CatalogJSON

/// The rules `protocol/commands.json` has to satisfy: it has only the fields its README names, each
/// command is defined once, and each published message is one of its commands.
public enum CommandFileRules {
  private static let fields: Set<String> = [
    "name", "title", "description", "type", "command1", "command2", "toAddress", "categories", "requirement",
    "fromEngine", "extendedFrom", "deprecated", "verification", "sources",
  ]
  private static let required = ["name", "title", "description", "type", "command1", "requirement", "sources"]
  /// The values a field can have, by field.
  private static let choices: [(field: String, values: [String])] = [
    ("type", ["standardDirect", "extendedDirect", "allLink", "broadcast"]),
    ("requirement", ["allDevices", "someDevices", "category", "optional"]),
    ("fromEngine", ["i1", "i2"]),
    ("toAddress", ["identity", "zero"]),
    ("extendedFrom", ["i2cs"]),
  ]

  /// The problems in the command file, one line each.
  ///
  /// - Parameters:
  ///   - file: The command file.
  ///   - messages: The messages file, which passed its schema, or `nil` when there is none.
  public static func problems(in file: JSONValue, messages: JSONValue?) -> [String] {
    var problems = file.members.map(\.key).filter { $0 != "formatVersion" && $0 != "commands" }
      .map { "unknown field \($0)" }

    if file.text("formatVersion")?.wholeMatch(of: #/[0-9]+\.[0-9]+/#) == nil {
      problems.append("formatVersion must be MAJOR.MINOR")
    }

    let commands = file.list("commands")

    if commands.isEmpty {
      problems.append("no commands")
    }

    for command in commands {
      problems += fieldProblems(command).map { "\(command.text("name") ?? "a command"): \($0)" }
    }

    problems += duplicates(commands)
    problems += (messages?.list("messages") ?? []).flatMap { disagreements(with: $0, in: commands) }

    return problems
  }

  private static func isByte(_ value: JSONValue) -> Bool {
    value.string?.wholeMatch(of: #/0x[0-9A-F]{2}/#) != nil
  }

  private static func isText(_ value: JSONValue) -> Bool {
    value.string?.isEmpty == false
  }

  private static func fieldProblems(_ command: JSONValue) -> [String] {
    var problems = command.members.map(\.key).filter { !fields.contains($0) }.map { "unknown field \($0)" }

    problems += required.filter { !command.has($0) }.map { "no \($0)" }

    for field in ["name", "title", "description"] where command[field].map(isText) == false {
      problems.append("\(field) must be text")
    }

    for (field, values) in choices {
      if let value = command[field], value.string.map(values.contains) != true {
        problems.append("\(field) must be one of \(values.joined(separator: ", "))")
      }
    }

    for field in ["command1", "command2"] where command[field].map(isByte) == false {
      problems.append("\(field) must be a byte, such as 0x11")
    }

    if let first = command.text("command1"), hexValue(first) >= 0xF0 {
      problems.append("an FX Command means what its maker chose, so a command set holds it")
    }

    if command.has("categories"), command.list("categories").isEmpty || !command.list("categories").allSatisfy(isByte) {
      problems.append("categories must be a list of bytes")
    }

    if let deprecated = command["deprecated"], deprecated != .bool(true) {
      problems.append("deprecated is true or left out")
    }

    if let verification = command["verification"],
      !["inferred", "conflicting"].contains(verification.text("status")) || verification["note"].map(isText) != true
        || verification.members.count != 2
    {
      problems.append("verification holds a status, inferred or conflicting, and a note")
    }

    if command.has("sources"), command.list("sources").isEmpty || !command.list("sources").allSatisfy(isText) {
      problems.append("sources must name a document")
    }

    return problems
  }

  /// Whether two commands could be read as each other: nothing on the wire or the device's
  /// category tells them apart.
  private static func collide(_ one: JSONValue, _ other: JSONValue) -> Bool {
    func differ(_ field: String) -> Bool {
      guard let mine = one.text(field), let theirs = other.text(field) else { return false }
      return mine != theirs
    }

    if differ("type") || differ("command1") || differ("command2") || differ("toAddress") {
      return false
    }

    let mine = Set(one.list("categories").compactMap(\.string))
    let theirs = Set(other.list("categories").compactMap(\.string))

    return mine.isEmpty || theirs.isEmpty || !mine.isDisjoint(with: theirs)
  }

  private static func duplicates(_ commands: [JSONValue]) -> [String] {
    var problems: [String] = []

    for (index, one) in commands.enumerated() {
      let name = one.text("name") ?? ""

      for other in commands.dropFirst(index + 1) {
        if other.text("name") == name {
          problems.append("the command name \(name) appears more than once")
        } else if collide(one, other) {
          problems.append("\(name) and \(other.text("name") ?? "") are the same command")
        }
      }
    }

    return problems
  }

  /// Where a published message and the commands differ. The message's command is the one with
  /// its name, or else one with its bytes, as a message that names one use of a command has.
  private static func disagreements(with message: JSONValue, in commands: [JSONValue]) -> [String] {
    let name = message.text("name") ?? ""
    let type =
      switch message.text("type") {
      case "allLinkBroadcast": "allLink"
      case "broadcast": "broadcast"
      default: message.text("form") == "extended" ? "extendedDirect" : "standardDirect"
      }

    func hasItsBytes(_ command: JSONValue) -> Bool {
      command.text("type") == type && command.text("command1") == message.text("command1")
        && (command.text("command2") == nil || message.text("command2") == nil
          || command.text("command2") == message.text("command2"))
        && (command.text("toAddress") == nil || command.text("toAddress") == message.text("toAddress"))
    }

    guard let command = commands.first(where: { $0.text("name") == name }) ?? commands.first(where: hasItsBytes) else {
      return ["the message \(name) is no command here"]
    }

    var differences = hasItsBytes(command) ? [] : ["bytes"]

    if let engine = message.text("fromEngine"), command.text("fromEngine") != engine {
      differences.append("fromEngine")
    }

    // A message sent to a device that leaves the engine to the product can't have a command that
    // claims a later one, except where every device has always had the command.
    if message.text("sender") != "device", message.text("fromEngine") == nil, command.text("fromEngine") == "i2" {
      differences.append("fromEngine")
    }

    if command.text("extendedFrom") != message.text("extendedFrom") {
      differences.append("extendedFrom")
    }

    return differences.map { "the message \(name) and the command \(command.text("name") ?? "") differ in \($0)" }
  }
}
