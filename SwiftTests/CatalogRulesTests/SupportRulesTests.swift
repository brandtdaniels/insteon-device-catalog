import CatalogJSON
import CatalogRules
import Testing

/// What a profile's record of command support is held to.
struct SupportRulesTests {
  private func commandSets() throws -> [String: JSONValue] {
    CommandSetRules.byId([
      try JSONParser.parse(#"{"id": "made", "operatingFlags": [{"name": "glow"}], "standardCommands": [{"name": "on", "command1": "0x11"}]}"#)
    ])
  }

  private func problems(_ records: String, sets: [String: JSONValue]? = nil) throws -> [String] {
    let profile = try JSONParser.parse(#"""
      {"model": "9001", "identities": [{"category": "0x01", "subcategory": "0x7D"}],
       "commandSets": [{"commandSet": "made", "category": "0x01", "subcategory": "0x7D"}],
       "commandSupport": \#(records)}
      """#)

    return ProfileRules.commandSetProblems(for: profile, commandSets: try sets ?? commandSets())
  }

  private func record(firmware: String = "0x41", supported: [String], notTested: [String] = []) -> String {
    let left = notTested.map { #"{"item": "\#($0)", "reason": "Not sent."}"# }.joined(separator: ",")

    return #"{"category": "0x01", "subcategory": "0x7D", "firmware": "\#(firmware)", "supported": [\#(supported.map { "\"\($0)\"" }.joined(separator: ","))], "notSupported": [], "notTested": [\#(left)]}"#
  }

  private let reads = ["read/engineVersion", "read/idRequest", "read/productData", "read/ping", "read/status", "read/allLinkDatabase"]

  @Test func aRecordWithAResultForEveryItemIsAccepted() throws {
    #expect(try problems("[\(record(supported: reads + ["command/on"], notTested: ["flag/glow"]))]") == [])
  }

  @Test func aRecordWithoutAResultForAnItemIsRefused() throws {
    #expect(try problems("[\(record(supported: reads + ["command/on"]))]") == [
      "9001.json: the command support of 0x01/0x7D firmware 0x41 has no result for flag/glow: give it as supported, notSupported or notTested"
    ])
  }

  @Test func anItemHasOneResultAndIsInTheCommandSet() throws {
    let found = try problems("[\(record(supported: reads + ["command/on", "flag/glow", "command/fly"], notTested: ["flag/glow"]))]")

    #expect(found == [
      "9001.json: the command support of 0x01/0x7D firmware 0x41 gives a result for command/fly, which the command set doesn't have",
      "9001.json: the command support of 0x01/0x7D firmware 0x41 gives flag/glow more than one result",
    ])
  }

  @Test func eachFirmwareVersionHasOneRecordOfItsOwn() throws {
    let all = reads + ["command/on", "flag/glow"]

    #expect(try problems("[\(record(supported: all)), \(record(firmware: "0x42", supported: all))]") == [])
    #expect(try problems("[\(record(supported: all)), \(record(supported: all))]") == [
      "9001.json: the command support of 0x01/0x7D firmware 0x41 is given twice"
    ])
  }

  @Test func theItemsAreEveryEntryAndTheReadsNoCommandSends() throws {
    let sets = CommandSetRules.byId([
      try JSONParser.parse(#"""
        {"id": "made",
         "operatingFlags": [{"name": "glow"}], "readings": [{"name": "count"}],
         "extendedSettings": {"values": [{"name": "level"}], "writes": [
           {"name": "setLevel", "bytes": [{"value": "level"}]}, {"name": "fuse", "bytes": [{"value": "hidden"}]}]},
         "flagCommands": [{"name": "seal"}],
         "standardCommands": [{"name": "poll", "command1": "0x0F"}, {"name": "dim", "command1": "0x19", "parameter": {}}],
         "extendedCommands": [{"name": "newer"}], "serialCommands": [{"name": "pair"}]}
        """#)
    ])

    #expect(try problems("[\(record(supported: []))]", sets: sets).count == 14)

    let all = ["read/engineVersion", "read/idRequest", "read/productData", "read/status", "read/allLinkDatabase", "flag/glow", "reading/count", "value/level",
               "write/fuse", "flagCommand/seal", "command/poll", "command/dim", "extended/newer", "serial/pair"]

    #expect(try problems("[\(record(supported: all))]", sets: sets) == [])
  }

  @Test func aVersionTheIdentityOrNoCommandSetCoversIsRefused() throws {
    let profile = try JSONParser.parse(#"""
      {"model": "9001", "identities": [{"category": "0x01", "subcategory": "0x7D", "firmware": {"from": "0x40", "through": "0x45"}}],
       "commandSets": [{"commandSet": "made", "category": "0x01", "subcategory": "0x7D", "firmware": {"only": ["0x41"]}}],
       "commandSupport": [\#(record(firmware: "0x50", supported: [])), \#(record(firmware: "0x42", supported: []))]}
      """#)

    #expect(ProfileRules.commandSetProblems(for: profile, commandSets: try commandSets()) == [
      "9001.json: the command support of 0x01/0x7D firmware 0x50 names a firmware version the product's identity doesn't cover",
      "9001.json: the command support of 0x01/0x7D firmware 0x42 has no command set for that version: give the profile's commandSets entry first",
    ])
  }
}
