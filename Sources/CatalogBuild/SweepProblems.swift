import CatalogJSON
import CatalogRules

extension RepositoryRoot {
  /// The path of a sweep's results.
  public func sweepPath(model: String, category: String, subcategory: String, firmware: String) -> String {
    "testing/sweeps/\(model)/\(category)-\(subcategory)-\(firmware).json"
  }

  /// The command sets whose devices can make a loud noise, as `testing/loud.json` lists them.
  public func loudCommandSets() throws(RepositoryError) -> JSONValue {
    try read("testing/loud.json")
  }

  /// The command space and the skip list a sweep follows, or `nil` in a tree that has no space.
  public func sweepDefinition() throws(RepositoryError) -> (space: JSONValue, skip: JSONValue)? {
    guard jsonFileNames(in: "testing").contains("command-space.json") else { return nil }

    return (try read("testing/command-space.json"), try read("testing/skip.json"))
  }

  /// What the sweeps get wrong: a bad skip list, a sweep that leaves a value out, and a record of
  /// command support with no sweep.
  func sweepProblems(profiles: [JSONValue], commandSets: [String: JSONValue]) throws(RepositoryError) -> [String] {
    guard let (space, skip) = try sweepDefinition() else { return [] }

    var problems = SweepRules.skipProblems(skip, space: space).map { "testing/skip.json: \($0)" }
    problems += SweepRules.coverageProblems(space: space, skip: skip, commandSets: commandSets)
    problems += SweepRules.loudProblems(try loudCommandSets(), commandSets: commandSets).map { "testing/loud.json: \($0)" }
    var found: Set<String> = []

    for profile in profiles {
      let model = profile.string(at: "model")
      var swept: Set<String> = []

      for name in jsonFileNames(in: "testing/sweeps/\(model)") {
        let path = "testing/sweeps/\(model)/\(name)"
        let sweep = try read(path)
        let identity = [sweep.string(at: "category"), sweep.string(at: "subcategory"), sweep.string(at: "firmware")]

        if path != sweepPath(model: model, category: identity[0], subcategory: identity[1], firmware: identity[2]) {
          problems.append("\(path): its name doesn't match the category, subcategory and firmware it gives")
        }

        swept.insert(identity.joined(separator: " "))
        problems += SweepRules.sweepProblems(sweep, space: space, skip: skip, profile: profile, commandSets: commandSets)
          .map { "\(path): \($0)" }
      }

      for record in profile.elements(at: "commandSupport") {
        let identity = [record.string(at: "category"), record.string(at: "subcategory"), record.string(at: "firmware")]
          .joined(separator: " ")
        let isOld = SweepRules.recordedBeforeSweeps.contains("\(model) \(identity)")

        found.insert("\(model) \(identity)")

        if swept.contains(identity) {
          if isOld { problems.append("\(model) \(identity) has a sweep now: take it off SweepRules.recordedBeforeSweeps") }
        } else if !isOld {
          problems.append("\(model).json: the command support of \(identity) has no sweep: run 'catalog sweep'")
        }
      }
    }

    let models = Set(profiles.map { $0.string(at: "model") })

    for entry in SweepRules.recordedBeforeSweeps.sorted() where !found.contains(entry) {
      if models.contains(String(entry.prefix { $0 != " " })) {
        problems.append("\(entry) has no record now: take it off SweepRules.recordedBeforeSweeps")
      }
    }

    return problems
  }
}

extension JSONValue {
  fileprivate func member(_ key: String) -> JSONValue? {
    guard case .object(let members) = self else { return nil }

    return members.first { $0.key == key }?.value
  }

  fileprivate func string(at key: String) -> String {
    guard case .string(let text)? = member(key) else { return "" }

    return text
  }

  fileprivate func elements(at key: String) -> [JSONValue] {
    guard case .array(let elements)? = member(key) else { return [] }

    return elements
  }
}
