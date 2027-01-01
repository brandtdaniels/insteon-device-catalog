import CatalogJSON
import CatalogRules
import CatalogSchema

extension RepositoryRoot {
  /// Every problem the catalog's profiles and command sets have, one line each, in the order the
  /// checks find them: each profile by file name (its schema errors, or else its own rules), the
  /// identities profiles share, each command set by file name (its schema errors, or else its own
  /// rules), each profile's use of the command sets, the document registry, the files that hold a
  /// dash, then each profile's and each command set's ruled-out terms and unregistered sources.
  ///
  /// A file that fails its schema gets no rule checks. The list is empty when every file passes.
  public func problems() throws -> [String] {
    try problems(deviceSchema: schema(.deviceProfile), commandSetSchema: schema(.commandSet))
  }

  /// The same checks against schemas the caller supplies.
  public func problems(deviceSchema: JSONValue, commandSetSchema: JSONValue) throws -> [String] {
    let deviceValidator = try SchemaValidator(schema: deviceSchema)
    let commandSetValidator = try SchemaValidator(schema: commandSetSchema)
    var problems: [String] = []
    var profiles: [JSONValue] = []
    var commandSets: [JSONValue] = []

    for file in try deviceFiles() {
      let schemaErrors = deviceValidator.errors(in: file.value).map { $0.report(file: file.name) }

      guard schemaErrors.isEmpty else {
        problems += schemaErrors
        continue
      }

      problems += ProfileRules.problems(in: file.value, fileStem: file.stem).map { "\(file.name): \($0)" }
      profiles.append(file.value)
    }

    problems += ProfileRules.overlappingIdentities(profiles)

    for file in try commandSetFiles() {
      let schemaErrors = commandSetValidator.errors(in: file.value).map { $0.report(file: file.name) }

      guard schemaErrors.isEmpty else {
        problems += schemaErrors
        continue
      }

      problems += CommandSetRules.problems(in: file.value, fileStem: file.stem).map { "\(file.name): \($0)" }
      commandSets.append(file.value)
    }

    problems += CommandSetRules.fallbackProblems(commandSets)

    let messages = try messagesFile()
    var validMessages: JSONValue?

    if let messages {
      let schemaErrors = try SchemaValidator(schema: schema(.messages)).errors(in: messages.value)
        .map { $0.report(file: messages.name) }

      if schemaErrors.isEmpty {
        validMessages = messages.value
        problems += ProtocolMessageRules.problems(in: messages.value, commandSets: commandSets, profiles: profiles)
          .map { "\(messages.name): \($0)" }
      } else {
        problems += schemaErrors
      }
    }

    let commands = try commandsFile()

    if let commands {
      problems += CommandFileRules.problems(in: commands.value, messages: validMessages).map { "\(commands.name): \($0)" }
    }

    let commandSetsById = CommandSetRules.byId(commandSets)

    for profile in profiles {
      problems += ProfileRules.commandSetProblems(for: profile, commandSets: commandSetsById)
    }

    problems += try sweepProblems(profiles: profiles, commandSets: commandSetsById)

    let registry = documentRegistry()
    problems += registry.problems
    problems += try dashProblems()

    for profile in profiles {
      let label = "\(memberText(profile, "model")).json"
      problems += TermRules.problems(label: label, in: profile)
      problems += registry.titles.map { SourceRules.problems(label: label, in: profile, titles: $0) } ?? []
    }

    for commandSet in commandSets {
      let label = "\(memberText(commandSet, "id")).json"
      problems += TermRules.problems(label: label, in: commandSet)
      problems += registry.titles.map { SourceRules.problems(label: label, in: commandSet, titles: $0) } ?? []
    }

    if let validMessages {
      problems += TermRules.problems(label: "messages.json", in: validMessages)
      problems += registry.titles.map { SourceRules.problems(label: "messages.json", in: validMessages, titles: $0) } ?? []
    }

    if let commands {
      problems += TermRules.problems(label: commands.name, in: commands.value)
      problems += registry.titles.map { SourceRules.problems(label: commands.name, in: commands.value, titles: $0) } ?? []
    }

    return problems
  }
}

/// The string member of an object, or an empty string.
private func memberText(_ object: JSONValue, _ key: String) -> String {
  guard case .object(let members) = object, case .string(let text)? = members.first(where: { $0.key == key })?.value else { return "" }

  return text
}
