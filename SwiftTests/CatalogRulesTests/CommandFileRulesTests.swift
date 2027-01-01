import CatalogJSON
import CatalogRules
import Foundation
import Testing

/// What the protocol's command file is held to beyond its schema.
struct CommandFileRulesTests {
  private func problems(_ commands: [String], commandSets: String = "[]", profiles: String = "[]") throws -> [String] {
    CommandFileRules.problems(
      in: try JSONParser.parse(#"{"commands": [\#(commands.joined(separator: ", "))]}"#),
      commandSets: try list(commandSets),
      profiles: try list(profiles)
    )
  }

  private func list(_ text: String) throws -> [JSONValue] {
    guard case .array(let elements) = try JSONParser.parse(text) else { return [] }
    return elements
  }

  private func command(_ name: String, _ more: String = "", command1: String = "0x0F") -> String {
    #"{"name": "\#(name)", "type": "standardDirect", "command1": "\#(command1)"\#(more)}"#
  }

  private func shared(_ name: String, _ more: String = "") -> String {
    command(name, #", "command2": "0x00", "sender": "controller", "effect": "readOnly", "idempotent": true\#(more)"#)
  }

  @Test func aCommandIsDefinedOnce() throws {
    #expect(try problems([command("knock")]) == [])
    #expect(try problems([command("knock"), command("knock")]) == [
      "the command name knock appears more than once", "knock and knock are the same command",
    ])
    #expect(try problems([command("knock"), command("tap", #", "command2": "0x01""#)]) == ["knock and tap are the same command"])
  }

  @Test(arguments: [
    (#", "command2": "0x00""#, #", "command2": "0x01""#),
    (#", "categories": ["0x01"]"#, #", "categories": ["0x02"]"#),
    (#", "toAddress": "identity""#, #", "toAddress": "zero""#),
  ])
  func commandsAreToldApart(one: String, other: String) throws {
    #expect(try problems([command("knock", one), command("tap", other)]) == [])
  }

  @Test func anFXCommandIsLeftToItsCommandSet() throws {
    #expect(try problems([command("knock", command1: "0xF0")]) == [
      "knock is an FX Command, which means what its maker chose, so a command set holds it",
    ])
  }

  @Test func variantsAreToldApartBySenderOrFixedBytes() throws {
    func variant(_ name: String, _ sender: String, _ more: String = "") -> String {
      let effect = sender == "controller" ? #", "effect": "readOnly", "idempotent": true"# : ""
      return #"{"name": "\#(name)", "sender": "\#(sender)"\#(effect)\#(more)}"#
    }
    let read = variant("read", "controller", #", "fixed": [{"byte": 2, "value": "0x00"}]"#)
    let write = variant("write", "controller", #", "fixed": [{"byte": 2, "value": "0x02"}]"#)
    let answer = variant("answer", "device")
    let record = command("record", #", "variants": [\#(read), \#(write), \#(answer)]"#)

    #expect(try problems([record]) == [])
    #expect(try problems([command("record", #", "variants": [\#(answer), \#(variant("echo", "device"))]"#)]) == [
      "answer and echo are the same command",
    ])
    #expect(try problems([record, command("read", command1: "0x10")]) == ["the command name read appears more than once"])
  }

  @Test func aCommandWithVariantsLeavesTheWireToThem() throws {
    let variants = ##"[{"name": "read", "sender": "device"}, {"name": "write", "sender": "device", "fixed": [{"byte": 2, "value": "0x02"}]}]"##
    let record = command("record", #", "reply": "nothing", "variants": \#(variants)"#)

    #expect(try problems([record]) == ["record has variants, so each states its own reply"])
  }

  @Test func onlyACommandSentToADeviceSaysWhatItDoes() throws {
    let bare = command("knock", #", "sender": "controller""#)
    let heard = command("pulse", #", "sender": "device", "effect": "readOnly""#, command1: "0x04")
    let unsent = command("hum", #", "idempotent": true"#, command1: "0x05")

    #expect(try problems([bare, heard, unsent]) == [
      "knock needs effect and idempotent",
      "pulse has effect or idempotent, which only a command a controller sends has",
      "hum has effect or idempotent, which only a command a controller sends has",
    ])
  }

  @Test func aMarkedValueIsInferredOrConflicting() throws {
    let seen = command("knock", #", "verification": {"status": "observed", "note": "N"}"#)
    let guessed = command("knock", #", "verification": {"status": "inferred", "note": "N"}"#)

    #expect(try problems([seen]) == ["knock is verified as inferred or conflicting, or not marked"])
    #expect(try problems([guessed]) == [])
  }

  @Test func aFixedCmd2LeavesNoParameterToAVariant() throws {
    let variants = ##"[{"name": "read", "sender": "device", "parameter": {"name": "n"}}, {"name": "write", "sender": "device", "fixed": [{"byte": 2, "value": "0x02"}]}]"##

    #expect(try problems([command("record", #", "command2": "0x00", "variants": \#(variants)"#)]) == [
      "record has a fixed command2, so a variant gives no parameter",
    ])
  }

  @Test func aReplyNamesACommand() throws {
    #expect(try problems([shared("knock", #", "reply": "acknowledgment""#)]) == [])
    #expect(try problems([shared("knock", #", "reply": "answer""#)]) == ["knock is answered by answer, which isn't a command"])
  }

  @Test func aCommandSetDoesNotDefineASharedCommandAgain() throws {
    let sets = #"[{"id": "made", "standardCommands": [{"name": "poke", "command1": "0x0F"}]}]"#

    #expect(try problems([shared("knock")], commandSets: sets) == [
      "the made command set's poke is the command knock, which is defined once",
    ])
    // A command no family shares may be in a command set.
    #expect(try problems([command("knock")], commandSets: sets) == [])
  }

  @Test func aSharedCommandWithAParameterTakesEveryCmd2() throws {
    let enter = command("enter", #", "sender": "controller", "effect": "link", "idempotent": true"#, command1: "0x09")
    let sets = #"[{"id": "made", "standardCommands": [{"name": "join", "command1": "0x09", "command2": "0x01"}]}]"#

    #expect(try problems([enter], commandSets: sets) == [
      "the made command set's join is the command enter, which is defined once",
    ])
  }

  private let profile = #"[{"model": "9001", "identities": [{"category": "0x01", "subcategory": "0x7D"}], "commandSupport": [{"category": "0x01", "subcategory": "0x7D", "firmware": "0x41", "supported": ["read/ping"]}]}]"#
  private let seen = #", "seenOn": [{"category": "0x01", "subcategory": "0x7D", "firmware": "0x41"}]"#

  @Test func aDeviceThatRefusedACommandIsNotListedAsSeen() throws {
    let refused = profile.replacingOccurrences(of: #""supported": ["read/ping"]"#, with: #""supported": [], "notSupported": [{"item": "read/ping"}]"#)

    #expect(try problems([shared("knock", #", "supportItem": "read/ping"\#(seen)"#)], profiles: refused) == [
      "knock lists 0x01/0x7D firmware 0x41 in seenOn, whose commandSupport lists read/ping as notSupported",
    ])
  }

  @Test func aDeviceThatTookACommandIsListedAsSeen() throws {
    #expect(try problems([shared("knock", #", "supportItem": "read/ping""#)], profiles: profile) == [
      "knock has no seenOn entry for 0x01/0x7D firmware 0x41, whose commandSupport lists read/ping as supported",
    ])
    #expect(try problems([shared("knock", #", "supportItem": "read/ping"\#(seen)"#)], profiles: profile) == [])
  }

  @Test func aDeviceSeenIsOneAProfileDescribes() throws {
    #expect(try problems([shared("knock", seen)]) == ["knock was seen on 0x01/0x7D, which no profile reports"])
  }
}
