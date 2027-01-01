import CatalogJSON

/// The rules `protocol/commands.json` has to satisfy beyond its schema: each command is defined
/// once, what is said about it fits who sends it, and what is said about hardware agrees with the
/// profiles.
public enum CommandFileRules {
  /// What says how a command is sent, answered and seen, which a command with variants leaves
  /// to each of them.
  private static let wireFields: Set<String> = [
    "sender", "parameter", "fixed", "data", "integrity", "reply", "replyValue", "effect", "idempotent", "supportItem", "seenOn",
  ]

  /// The problems in the command file, one line each.
  ///
  /// - Parameters:
  ///   - file: The command file, which passed its schema.
  ///   - commandSets: The command sets, which may not define a shared command again.
  ///   - profiles: The profiles, whose identities and command support the commands answer to.
  public static func problems(in file: JSONValue, commandSets: [JSONValue], profiles: [JSONValue]) -> [String] {
    let commands = file.list("commands")
    let sent = commands.flatMap(uses)
    var problems: [String] = []

    var names: Set<String> = []

    for name in commands.flatMap({ [$0] + $0.list("variants") }).map({ $0.text("name") ?? "" }) where !names.insert(name).inserted {
      problems.append("the command name \(name) appears more than once")
    }

    problems += commands.filter { hexValue($0.text("command1") ?? "") >= 0xF0 }
      .map { "\($0.text("name") ?? "") is an FX Command, which means what its maker chose, so a command set holds it" }

    for command in commands where command.has("variants") {
      let stated = command.members.map(\.key).filter(wireFields.contains)
      problems += stated.map { "\(command.text("name") ?? "") has variants, so each states its own \($0)" }
    }

    for command in Self.stated(by: commands) where ["observed", "documented"].contains(command["verification"]?.text("status")) {
      // Hardware is recorded in seenOn, which names the firmware.
      problems.append("\(command.text("name") ?? "") is verified as inferred or conflicting, or not marked")
    }

    for command in commands where command.has("command2") && command.list("variants").contains(where: { $0.has("parameter") }) {
      problems.append("\(command.text("name") ?? "") has a fixed command2, so a variant gives no parameter")
    }

    problems += duplicates(commands)
    problems += commands.flatMap(indistinctVariants)

    for command in sent {
      let name = command.text("name") ?? ""

      if command.text("sender") == "controller" {
        if !command.has("effect") || !command.has("idempotent") {
          problems.append("\(name) needs effect and idempotent")
        }
      } else if command.has("effect") || command.has("idempotent") {
        problems.append("\(name) has effect or idempotent, which only a command a controller sends has")
      }

      if let reply = command.text("reply"), reply != "acknowledgment", !names.contains(reply) {
        problems.append("\(name) is answered by \(reply), which isn't a command")
      }
    }

    problems += redefinitions(of: sent, in: commandSets)
    problems += hardwareProblems(sent, profiles: profiles)

    return problems
  }

  /// Every command and variant, as the file states them.
  private static func stated(by commands: [JSONValue]) -> [JSONValue] {
    commands.flatMap { [$0] + $0.list("variants") }
  }

  /// A command as it goes on the wire: itself, or each of its variants with the command's bytes.
  private static func uses(_ command: JSONValue) -> [JSONValue] {
    guard command.has("variants") else { return [command] }

    let bytes = command.members.filter { ["type", "command1", "command2", "fromEngine"].contains($0.key) }

    return command.list("variants").map { .object($0.members + bytes) }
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
      for other in commands.dropFirst(index + 1) where collide(one, other) {
        problems.append("\(one.text("name") ?? "") and \(other.text("name") ?? "") are the same command")
      }
    }

    return problems
  }

  /// The variants of a command that neither their sender nor their fixed bytes tell apart.
  private static func indistinctVariants(_ command: JSONValue) -> [String] {
    var shapes: [String: String] = [:]
    var problems: [String] = []

    for variant in command.list("variants") {
      let name = variant.text("name") ?? ""
      let fixed = variant.list("fixed").map { "\($0.number("byte") ?? 0)=\($0.text("value") ?? "")" }
      let shape = ([variant.text("sender") ?? ""] + fixed).joined(separator: "|")

      if let first = shapes[shape] {
        problems.append("\(first) and \(name) are the same command")
      } else {
        shapes[shape] = name
      }
    }

    return problems
  }

  /// The commands of a command set that send what a shared command sent to a device already does.
  private static func redefinitions(of sent: [JSONValue], in commandSets: [JSONValue]) -> [String] {
    let direct = sent.filter { $0.text("sender") == "controller" && !$0.has("fixed") }
    var problems: [String] = []

    for commandSet in commandSets {
      for (section, type) in [("standardCommands", "standardDirect"), ("extendedCommands", "extendedDirect")] {
        for command in commandSet.list(section) {
          // A command with neither a cmd2 nor a parameter sends cmd2 0x00.
          let command2 = command.text("command2") ?? (command.has("parameter") ? nil : "0x00")
          // A shared command with no fixed cmd2 takes every cmd2.
          let same = direct.first { shared in
            shared.text("type") == type && shared.text("command1") == command.text("command1")
              && (shared.text("command2").map { $0 == command2 } ?? true)
          }

          if let same {
            problems.append(
              "the \(commandSet.text("id") ?? "") command set's \(command.text("name") ?? "") is the command \(same.text("name") ?? ""), which is defined once"
            )
          }
        }
      }
    }

    return problems
  }

  /// Where `seenOn` and the profiles disagree.
  private static func hardwareProblems(_ sent: [JSONValue], profiles: [JSONValue]) -> [String] {
    func identity(_ value: JSONValue) -> String {
      "\(value.text("category") ?? "")/\(value.text("subcategory") ?? "")"
    }

    let identities = Set(profiles.flatMap { $0.list("identities").map(identity) })
    let records = profiles.flatMap { $0.list("commandSupport") }
    var problems: [String] = []

    for command in sent {
      let name = command.text("name") ?? ""
      var seen: Set<String> = []

      for entry in command.list("seenOn") {
        guard identities.contains(identity(entry)) else {
          problems.append("\(name) was seen on \(identity(entry)), which no profile reports")
          continue
        }

        seen.insert("\(identity(entry)) firmware \(entry.text("firmware") ?? "")")
      }

      guard let item = command.text("supportItem") else { continue }

      for record in records where record.list("notSupported").contains(where: { $0.text("item") == item }) {
        let device = "\(identity(record)) firmware \(record.text("firmware") ?? "")"

        if seen.contains(device) {
          problems.append("\(name) lists \(device) in seenOn, whose commandSupport lists \(item) as notSupported")
        }
      }

      for record in records where record.list("supported").contains(where: { $0.string == item }) {
        let device = "\(identity(record)) firmware \(record.text("firmware") ?? "")"

        if !seen.contains(device) {
          problems.append("\(name) has no seenOn entry for \(device), whose commandSupport lists \(item) as supported")
        }
      }
    }

    return problems
  }
}
