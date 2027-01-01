import CatalogJSON

/// The rules the protocol's messages have to satisfy beyond their schema: each is defined once,
/// and what is said about hardware agrees with the profiles.
public enum ProtocolMessageRules {
  /// The problems in the messages file, one line each.
  ///
  /// - Parameters:
  ///   - file: The messages file, which passed its schema.
  ///   - commandSets: The command sets, which may not define a message again.
  ///   - profiles: The profiles, whose identities and command support the messages answer to.
  public static func problems(in file: JSONValue, commandSets: [JSONValue], profiles: [JSONValue]) -> [String] {
    let messages = file.list("messages")
    var problems: [String] = []
    var names: Set<String> = []

    for message in messages {
      let name = message.text("name") ?? ""

      if !names.insert(name).inserted {
        problems.append("the message name \(name) appears more than once")
      }
    }

    var shapes: [String: String] = [:]

    for message in messages {
      let name = message.text("name") ?? ""
      let key = shape(of: message)

      if let first = shapes[key] {
        problems.append("\(first) and \(name) are the same message")
      } else {
        shapes[key] = name
      }

      if let reply = message.text("reply"), reply != "acknowledgment", !names.contains(reply) {
        problems.append("\(name) is answered by \(reply), which isn't a message")
      }

      if message.text("sender") == "controller" {
        if !message.has("effect") || !message.has("idempotent") {
          problems.append("\(name) needs effect and idempotent")
        }
      } else if message.has("effect") || message.has("idempotent") {
        problems.append("\(name) is sent by a device, so it has no effect or idempotent")
      }
    }

    problems += redefinitions(of: messages, in: commandSets)
    problems += hardwareProblems(messages, profiles: profiles)

    return problems
  }

  /// What tells one message from another on the wire.
  private static func shape(of message: JSONValue) -> String {
    let fixed = message.list("fixed").map { "\($0.number("byte") ?? 0)=\($0.text("value") ?? "")" }
    let parts = ["sender", "type", "form", "command1", "command2", "toAddress"].map { message.text($0) ?? "*" }

    return (parts + fixed).joined(separator: "|")
  }

  /// The commands of a command set that send what a message sent to a device already does.
  private static func redefinitions(of messages: [JSONValue], in commandSets: [JSONValue]) -> [String] {
    let direct = messages.filter { $0.text("sender") == "controller" && $0.text("type") == "direct" && !$0.has("fixed") }
    var problems: [String] = []

    for commandSet in commandSets {
      for (section, form) in [("standardCommands", "standard"), ("extendedCommands", "extended")] {
        for command in commandSet.list(section) {
          // A command with neither a cmd2 nor a parameter sends cmd2 0x00.
          let command2 = command.text("command2") ?? (command.has("parameter") ? nil : "0x00")
          // A message with no fixed cmd2 takes every cmd2.
          let same = direct.first { message in
            message.text("form") == form && message.text("command1") == command.text("command1")
              && (message.text("command2").map { $0 == command2 } ?? true)
          }

          if let same {
            problems.append(
              "the \(commandSet.text("id") ?? "") command set's \(command.text("name") ?? "") is the message \(same.text("name") ?? ""), which is defined once"
            )
          }
        }
      }
    }

    return problems
  }

  /// Where `seenOn` and the profiles disagree.
  private static func hardwareProblems(_ messages: [JSONValue], profiles: [JSONValue]) -> [String] {
    func identity(_ value: JSONValue) -> String {
      "\(value.text("category") ?? "")/\(value.text("subcategory") ?? "")"
    }

    let identities = Set(profiles.flatMap { $0.list("identities").map(identity) })
    let records = profiles.flatMap { $0.list("commandSupport") }
    var problems: [String] = []

    for message in messages {
      let name = message.text("name") ?? ""
      var seen: Set<String> = []

      for entry in message.list("seenOn") {
        guard identities.contains(identity(entry)) else {
          problems.append("\(name) was seen on \(identity(entry)), which no profile reports")
          continue
        }

        seen.insert("\(identity(entry)) firmware \(entry.text("firmware") ?? "")")
      }

      guard let item = message.text("supportItem") else { continue }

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
