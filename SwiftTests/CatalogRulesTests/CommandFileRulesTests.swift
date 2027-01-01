import CatalogJSON
import CatalogRules
import Testing

/// What the protocol's command file is held to.
struct CommandFileRulesTests {
  private func problems(_ commands: String, messages: String = "[]", version: String = "0.1") throws -> [String] {
    CommandFileRules.problems(
      in: try JSONParser.parse(#"{"formatVersion": "\#(version)", "commands": \#(commands)}"#),
      messages: try JSONParser.parse(#"{"messages": \#(messages)}"#)
    )
  }

  private func command(_ name: String, _ more: String = "", command1: String = "0x0F") -> String {
    #"{"name": "\#(name)", "title": "T", "description": "D", "type": "standardDirect", "command1": "\#(command1)", "requirement": "optional", "sources": ["S"]\#(more)}"#
  }

  @Test func aCompleteCommandPasses() throws {
    let full = command(
      "knock",
      #", "command2": "0x00", "toAddress": "zero", "categories": ["0x01"], "fromEngine": "i2", "extendedFrom": "i2cs", "deprecated": true, "verification": {"status": "inferred", "note": "N"}"#
    )

    #expect(try problems("[\(full)]") == [])
  }

  @Test func theFileStatesAVersionAndCommands() throws {
    #expect(try problems("[]", version: "1") == ["formatVersion must be MAJOR.MINOR", "no commands"])
  }

  @Test func aCommandHasOnlyTheDocumentedFields() throws {
    let bare = #"{"name": "knock", "colour": "red"}"#

    #expect(try problems("[\(bare)]") == [
      "knock: unknown field colour", "knock: no title", "knock: no description", "knock: no type",
      "knock: no command1", "knock: no requirement", "knock: no sources",
    ])
  }

  @Test(arguments: [
    (#", "command2": "0x0a""#, "command2 must be a byte, such as 0x11"),
    (#", "fromEngine": "i3""#, "fromEngine must be one of i1, i2"),
    (#", "toAddress": "me""#, "toAddress must be one of identity, zero"),
    (#", "extendedFrom": "i2""#, "extendedFrom must be one of i2cs"),
    (#", "categories": []"#, "categories must be a list of bytes"),
    (#", "deprecated": false"#, "deprecated is true or left out"),
    (#", "verification": {"status": "documented", "note": "N"}"#, "verification holds a status, inferred or conflicting, and a note"),
    (#", "verification": {"status": "inferred"}"#, "verification holds a status, inferred or conflicting, and a note"),
  ])
  func aValueIsOneTheReadmeAllows(field: String, problem: String) throws {
    #expect(try problems("[\(command("knock", field))]") == ["knock: \(problem)"])
  }

  @Test func anFXCommandIsLeftToItsCommandSet() throws {
    #expect(try problems("[\(command("knock", command1: "0xF0"))]") == [
      "knock: an FX Command means what its maker chose, so a command set holds it",
    ])
  }

  @Test func aCommandIsDefinedOnce() throws {
    #expect(try problems("[\(command("knock")), \(command("knock"))]") == ["the command name knock appears more than once"])
    #expect(try problems("[\(command("knock")), \(command("tap", #", "command2": "0x01""#))]") == ["knock and tap are the same command"])
  }

  @Test(arguments: [
    (#", "command2": "0x00""#, #", "command2": "0x01""#),
    (#", "categories": ["0x01"]"#, #", "categories": ["0x02"]"#),
    (#", "toAddress": "identity""#, #", "toAddress": "zero""#),
  ])
  func commandsAreToldApart(one: String, other: String) throws {
    #expect(try problems("[\(command("knock", one)), \(command("tap", other))]") == [])
  }

  private func message(_ name: String, _ more: String = "", type: String = "direct") -> String {
    #"{"name": "\#(name)", "type": "\#(type)", "form": "standard", "command1": "0x0F"\#(more)}"#
  }

  @Test func eachMessageIsACommand() throws {
    let commands = "[\(command("knock"))]"

    #expect(try problems(commands, messages: "[\(message("knock")), \(message("poke", #", "command2": "0x00""#))]") == [])
    #expect(try problems(commands, messages: "[\(message("recall", type: "allLinkBroadcast"))]") == [
      "the message recall is no command here",
    ])
  }

  @Test func aMessageAgreesWithTheCommandOfItsName() throws {
    let commands = "[\(command("knock", #", "command2": "0x00", "fromEngine": "i2", "extendedFrom": "i2cs""#))]"
    let other = message("knock", #", "command2": "0x01", "fromEngine": "i1""#)

    #expect(try problems(commands, messages: "[\(other)]") == [
      "the message knock and the command knock differ in bytes",
      "the message knock and the command knock differ in fromEngine",
      "the message knock and the command knock differ in extendedFrom",
    ])
    #expect(try problems(commands, messages: "[\(message("knock", #", "extendedFrom": "i2cs""#))]") == [
      "the message knock and the command knock differ in fromEngine",
    ])
    // What a device sends says nothing of the engines that take the command.
    #expect(try problems(commands, messages: "[\(message("knock", #", "sender": "device", "extendedFrom": "i2cs""#))]") == [])
  }

  @Test func aToAddressKeepsOneMessageFromStandingInForAnother() throws {
    let commands = "[\(command("radio", #", "toAddress": "zero""#))]"

    #expect(try problems(commands, messages: "[\(message("phase", #", "toAddress": "identity""#))]") == [
      "the message phase is no command here",
    ])
  }
}
