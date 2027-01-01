import CatalogJSON
import CatalogRules
import Testing

/// What a sweep of a device's command space is held to.
struct SweepRulesTests {
  private func json(_ text: String) throws -> JSONValue {
    try JSONParser.parse(text)
  }

  private func space() throws -> JSONValue {
    try json(#"{"standard": {"first": "0x0F", "last": "0x10"}, "setFlags": {"first": "0x0C", "last": "0x0D"}}"#)
  }

  private func problems(_ results: String, skip: String = #"[{"item": "setFlags/0x0C", "reason": "Cuts off."}]"#) throws -> [String] {
    let profile = try json(#"{"commandSets": [{"commandSet": "made", "category": "0x01", "subcategory": "0x7D"}]}"#)
    let sets = ["made": try json(#"{"operatingFlags": [{"name": "mute", "on": "0x0D", "off": "0x0C", "writeGuard": "keep"}]}"#)]
    let sweep = try json(#"{"category": "0x01", "subcategory": "0x7D", "firmware": "0x41", "results": \#(results)}"#)

    return SweepRules.sweepProblems(sweep, space: try space(), skip: try json(skip), profile: profile, commandSets: sets)
  }

  @Test func aProfileOrIdentityUsingAListedCommandSetIsLoud() throws {
    let horn = try json(#"{"identities": [{"category": "0x01", "subcategory": "0x7D"}], "commandSets": [{"commandSet": "horn"}]}"#)
    let quiet = try json(#"{"identities": [{"category": "0x01", "subcategory": "0x7E"}], "commandSets": [{"commandSet": "quiet"}]}"#)
    func loud(_ profile: JSONValue, subcategory: String, list: String = #"["horn"]"#) throws -> [String] {
      SweepRules.loudCommandSets(profile, among: [horn, quiet], category: "0x01", subcategory: subcategory, loud: try json(list))
    }

    #expect(try loud(horn, subcategory: "0x7D") == ["horn"])
    #expect(try loud(quiet, subcategory: "0x7D") == ["horn"])
    #expect(try loud(quiet, subcategory: "0x7d") == ["horn"])
    #expect(try loud(quiet, subcategory: "0x7E") == [])
    #expect(try loud(horn, subcategory: "0x7D", list: #"["bell"]"#) == [])
  }

  @Test func aLoudListThatCouldLetASweepRunIsRefused() throws {
    let sets = ["horn": try json("{}")]

    #expect(SweepRules.loudProblems(try json(#"["horn"]"#), commandSets: sets) == [])
    #expect(SweepRules.loudProblems(try json(#"["bell", 1]"#), commandSets: sets) == [
      "names bell, which is no command set", "holds something that isn't a command set's name",
    ])
    #expect(SweepRules.loudProblems(try json(#"{"horn": true}"#), commandSets: sets) == ["isn't a list of command sets"])
  }

  @Test func theSpaceDoesNotDependOnTheCatalog() throws {
    #expect(SweepRules.items(of: try space()).map(\.name) == ["standard/0x0F", "standard/0x10", "setFlags/0x0C", "setFlags/0x0D"])
  }

  @Test func everyValueTestedOrSkippedIsAccepted() throws {
    #expect(try problems(#"{"standard/0x0F": "ack", "standard/0x10": "nak 0xFD", "setFlags/0x0D": "silent"}"#) == [])
  }

  @Test func aValueNeitherTestedNorSkippedIsRefused() throws {
    #expect(try problems(#"{"standard/0x0F": "ack"}"#) == ["has 2 values neither tested nor skipped, from standard/0x10"])
  }

  @Test func refusedCountsOnlyWhereTheCommandSetGuardsTheValue() throws {
    #expect(try problems(#"{"standard/0x0F": "refused", "standard/0x10": "ack", "setFlags/0x0D": "refused"}"#) == [
      "gives standard/0x0F as refused, but no guard of its command set covers it: test it or skip it"
    ])
  }

  @Test func aResultHoldsNothingElse() throws {
    #expect(try problems(#"{"standard/0x0F": "ack 11.22.33", "standard/0x10": "ack", "setFlags/0x0D": "ack"}"#) == [
      "gives standard/0x0F a result that isn't ack, nak 0xNN, silent or refused"
    ])
  }

  @Test func aSkipNamesAValueOfTheSpaceAndWhy() throws {
    let found = SweepRules.skipProblems(try json(#"[{"item": "standard/0x99", "reason": ""}]"#), space: try space())

    #expect(found == [
      "skips standard/0x99, which isn't in the command space",
      "skips standard/0x99 without a reason",
    ])
  }

  @Test func aSendersFailureIsNotAResult() {
    #expect(SweepRules.result(status: 0, output: "Sending\nACK: 02 50\n") == "ack")
    #expect(SweepRules.result(status: 1, output: "NAK: unknown (cmd2 0xfd)\n") == "nak 0xFD")
    #expect(SweepRules.result(status: 1, output: "Device 11.22.33 didn't answer.") == "silent")
    #expect(SweepRules.result(status: 1, output: "insteon never sends it as given.") == "refused")
    #expect(SweepRules.result(status: 1, output: "the connection to the modem closed") == nil)
    #expect(SweepRules.result(status: 1, output: "The modem didn't answer.") == nil)
  }

  @Test func theDeviceMustBeTheOneNamed() {
    let output = #"note {"category": "0x01", "subcategory": "0x7D", "firmwareVersion": "0x41"}"#

    #expect(SweepRules.identifies(output, category: "0x01", subcategory: "0x7D", firmware: "0x41"))
    #expect(!SweepRules.identifies(output, category: "0x01", subcategory: "0x7D", firmware: "0x42"))
    #expect(!SweepRules.identifies("no answer", category: "0x01", subcategory: "0x7D", firmware: "0x41"))
  }

  @Test func theFirmwareSelectsTheEngine() throws {
    let profile = try json(
      #"{"engines": [{"engine": "i2cs", "category": "0x01", "subcategory": "0x7D", "firmware": {"only": ["0x42"]}}]}"#)

    #expect(SweepRules.takesExtendedFlags(profile, category: "0x01", subcategory: "0x7D", firmware: "0x42"))
    #expect(!SweepRules.takesExtendedFlags(profile, category: "0x01", subcategory: "0x7D", firmware: "0x38"))
  }

  @Test func aDestructiveCommandIsSkippedAndNoKindIsEmpty() throws {
    let sets = ["made": try json(#"{"standardCommands": [{"command1": "0x10", "effect": "destructive"}]}"#)]

    #expect(SweepRules.coverageProblems(space: try space(), skip: try json("[]"), commandSets: sets) == [
      "testing/command-space.json: has no getFlags values",
      "testing/command-space.json: has no extended values",
      "testing/skip.json: doesn't skip standard/0x10, which a command set calls destructive",
    ])
  }

  @Test func onlyAChangedWritableSettingIsPutBack() throws {
    func list(_ blink: String, _ count: String) -> String {
      "Reading the settings...\n[\n {\"name\": \"glow\", \"value\": \"\(blink)\", \"isWritable\": true},\n"
        + " {\"name\": \"count\", \"value\": \"\(count)\", \"isWritable\": false}\n]"
    }

    let changed = try #require(SweepRules.changedSettings(before: list("on", "1"), after: list("off", "2")))

    #expect(changed.map(\.name) == ["glow"])
    #expect(changed.map(\.value) == ["on"])
    #expect(SweepRules.changedSettings(before: "no answer", after: list("off", "2")) == nil)
  }

  @Test func aSettingNoLongerReadIsStillToPutBackAndAButtonMaskIsWrittenAsSetTakesIt() throws {
    let before = #"[{"name": "mask", "value": "buttons 1, 3", "isWritable": true}]"#
    let after = #"[{"name": "mask", "isWritable": true}]"#

    #expect(try #require(SweepRules.changedSettings(before: before, after: after)).map(\.value) == ["1,3"])
    #expect(SweepRules.settingsList("Reading the settings of 11.22.33...\n\(before)") == before)
  }
}
