import CatalogJSON
import CatalogRules
import Testing

/// What a flag's effect, a command set's category fallback, a relay's switched state and a link
/// byte's default are held to.
struct OperatingEffectRulesTests {
  // A flag with its own effect shares a cmd2 with a command, which must say the same.
  @Test func aFlagsEffectHoldsForSetOperatingFlagsWithItsCmd2() throws {
    let commandSet = try Fixtures.commandSet("siren").setting(
      ["standardCommands"], """
      [{"name": "disarm", "description": "Disarms.", "effect": "configuration", "idempotent": true, "command1": "0x20", "command2": "0x04"}]
      """)

    #expect(try Fixtures.problems(commandSet).contains(
      "the disarmed flag and the disarm command both send Set Operating Flags with cmd2 0x04, so they need the same effect and idempotent"))
  }

  @Test func onlyARelayRecordsASwitchedState() throws {
    let commandSet = try Fixtures.commandSet("switchLincDimmer").setting(["groupTypes", .index(0), "recordsSwitchedState"], "true")

    #expect(try Fixtures.problems(commandSet) == ["the light group type records a switched state, which only a relay group type does"])
  }

  @Test func aCategoryFallbackHasOneGroupType() throws {
    let commandSet = try Fixtures.commandSet("globalLine").setting(["categoryFallback"], #"{"category": "0x01", "linksAtLoadLevel": true}"#)

    #expect(try Fixtures.problems(commandSet) == ["a categoryFallback takes exactly one group type"])
  }

  @Test func aByteWithAValueHasNoDefault() throws {
    let commandSet = try Fixtures.commandSet("fanLinc").setting(["groupTypes", .index(0), "linkData", "responder", .index(0), "value"], #""0x00""#)
      .setting(["groupTypes", .index(0), "linkData", "responder", .index(0), "default"], #""0x00""#)

    #expect(try Fixtures.problems(commandSet).contains { $0.hasSuffix("has a value, so it takes no default") })
  }

  @Test func twoCommandSetsCannotServeOneCategory() throws {
    let sets = try ["first", "second"].map { name in
      try JSONParser.parse(#"{"id": "\#(name)", "categoryFallback": {"category": "0x01", "linksAtLoadLevel": true}}"#)
    }

    #expect(CommandSetRules.fallbackProblems(sets) == ["first and second are both the fallback for category 0x01"])
  }

  @Test func aLinkingFlowDoesNotChangeAFlagThatActs() throws {
    let commandSet = try Fixtures.commandSet("siren").setting(["linkingChanges"], #"[{"flag": "disarmed"}]"#)

    #expect(try Fixtures.problems(commandSet).contains("linkingChanges names 'disarmed', which isn't configuration, so no linking flow may change it"))
  }
}
