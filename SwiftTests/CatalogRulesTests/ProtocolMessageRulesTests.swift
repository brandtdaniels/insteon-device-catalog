import CatalogJSON
import CatalogRules
import Testing

/// What the protocol's messages are held to beyond their schema.
struct ProtocolMessageRulesTests {
  private func problems(
    _ messages: String, commandSets: String = "[]", profiles: String = "[]"
  ) throws -> [String] {
    ProtocolMessageRules.problems(
      in: try JSONParser.parse(#"{"messages": \#(messages)}"#),
      commandSets: try list(commandSets),
      profiles: try list(profiles)
    )
  }

  private func list(_ text: String) throws -> [JSONValue] {
    guard case .array(let elements) = try JSONParser.parse(text) else { return [] }
    return elements
  }

  private func sent(_ name: String, _ more: String = "") -> String {
    #"{"name": "\#(name)", "sender": "controller", "type": "direct", "form": "standard", "command1": "0x0F", "command2": "0x00", "effect": "readOnly", "idempotent": true\#(more)}"#
  }

  @Test func aMessageIsDefinedOnce() throws {
    #expect(try problems("[\(sent("knock"))]") == [])
    #expect(try problems("[\(sent("knock")), \(sent("knock"))]") == [
      "the message name knock appears more than once",
      "knock and knock are the same message",
    ])
    #expect(try problems("[\(sent("knock")), \(sent("tap"))]") == ["knock and tap are the same message"])
  }

  @Test func whatTellsMessagesApartIsAFixedByteOrTheToAddress() throws {
    let read = sent("read", #", "fixed": [{"byte": 2, "value": "0x00"}]"#)
    let write = sent("write", #", "fixed": [{"byte": 2, "value": "0x02"}]"#)

    #expect(try problems("[\(read), \(write)]") == [])
  }

  @Test func aReplyNamesAMessage() throws {
    #expect(try problems("[\(sent("knock", #", "reply": "acknowledgment""#))]") == [])
    #expect(try problems("[\(sent("knock", #", "reply": "answer""#))]") == ["knock is answered by answer, which isn't a message"])
  }

  @Test func onlyAMessageSentToADeviceSaysWhatItDoes() throws {
    let bare = #"{"name": "knock", "sender": "controller", "type": "direct", "form": "standard", "command1": "0x0F"}"#
    let heard = #"{"name": "pulse", "sender": "device", "type": "broadcast", "form": "standard", "command1": "0x04", "effect": "readOnly"}"#

    #expect(try problems("[\(bare), \(heard)]") == [
      "knock needs effect and idempotent",
      "pulse is sent by a device, so it has no effect or idempotent",
    ])
  }

  @Test func aCommandSetDoesNotDefineAMessageAgain() throws {
    let sets = #"[{"id": "made", "standardCommands": [{"name": "poke", "command1": "0x0F"}]}]"#

    #expect(try problems("[\(sent("knock"))]", commandSets: sets) == [
      "the made command set's poke is the message knock, which is defined once"
    ])
  }

  @Test func aMessageWithAParameterTakesEveryCmd2() throws {
    let enter = #"{"name": "enter", "sender": "controller", "type": "direct", "form": "standard", "command1": "0x09", "parameter": {"name": "group"}, "effect": "link", "idempotent": true}"#
    let sets = #"[{"id": "made", "standardCommands": [{"name": "join", "command1": "0x09", "command2": "0x01"}]}]"#

    #expect(try problems("[\(enter)]", commandSets: sets) == [
      "the made command set's join is the message enter, which is defined once"
    ])
  }

  @Test func aDeviceThatRefusedAMessageIsNotListedAsSeen() throws {
    let message = sent("knock", #", "supportItem": "read/ping", "seenOn": [{"category": "0x01", "subcategory": "0x7D", "firmware": "0x41"}]"#)
    let profile = #"[{"model": "9001", "identities": [{"category": "0x01", "subcategory": "0x7D"}], "commandSupport": [{"category": "0x01", "subcategory": "0x7D", "firmware": "0x41", "supported": [], "notSupported": [{"item": "read/ping"}]}]}]"#

    #expect(try problems("[\(message)]", profiles: profile) == [
      "knock lists 0x01/0x7D firmware 0x41 in seenOn, whose commandSupport lists read/ping as notSupported"
    ])
  }

  @Test func aDeviceThatTookAMessageIsListedAsSeen() throws {
    let message = sent("knock", #", "supportItem": "read/ping""#)
    let profile = #"[{"model": "9001", "identities": [{"category": "0x01", "subcategory": "0x7D"}], "commandSupport": [{"category": "0x01", "subcategory": "0x7D", "firmware": "0x41", "supported": ["read/ping"]}]}]"#

    #expect(try problems("[\(message)]", profiles: profile) == [
      "knock has no seenOn entry for 0x01/0x7D firmware 0x41, whose commandSupport lists read/ping as supported"
    ])
    let seen = sent("knock", #", "supportItem": "read/ping", "seenOn": [{"category": "0x01", "subcategory": "0x7D", "firmware": "0x41"}]"#)

    #expect(try problems("[\(seen)]", profiles: profile) == [])
  }

  @Test func aDeviceSeenIsOneAProfileDescribes() throws {
    let seen = sent("knock", #", "seenOn": [{"category": "0x01", "subcategory": "0x7E", "firmware": "0x41"}]"#)

    #expect(try problems("[\(seen)]") == ["knock was seen on 0x01/0x7E, which no profile reports"])
  }
}
