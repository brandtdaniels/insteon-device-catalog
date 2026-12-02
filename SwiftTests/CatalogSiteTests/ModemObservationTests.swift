import Foundation
import Testing

/// What a USB Modem 2413U running firmware 0x9E answered, as the catalog records it.
struct ModemObservationTests {
  static func file(_ path: String) throws -> [String: Any] {
    let data = try Data(contentsOf: CatalogRepository.url.appendingPathComponent(path))

    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
  }

  static func command(_ name: String) throws -> [String: Any] {
    let set = try file("commandSets/modem.json")
    let commands = try #require(set["serialCommands"] as? [[String: Any]])

    return try #require(commands.first { $0["name"] as? String == name })
  }

  static func mark(of name: String) throws -> [String: Any] {
    try #require(try command(name)["verification"] as? [String: Any])
  }

  /// The read-only commands the modem was asked, and the mark each earns.
  static let asked: [(name: String, status: String)] = [
    ("getImInfo", "observed"),
    ("getImConfiguration", "conflicting"),
    ("getFirstAllLinkRecord", "observed"),
    ("getNextAllLinkRecord", "observed"),
    ("getAllLinkRecordForSender", "observed")
  ]

  @Test(arguments: asked) func recordsWhatTheModemAnswered(_ asked: (name: String, status: String)) throws {
    let mark = try Self.mark(of: asked.name)
    let note = try #require(mark["note"] as? String)

    #expect(mark["status"] as? String == asked.status)
    #expect(mark["firmware"] as? [String] == ["0x9E"])
    #expect(note.contains("Seen on a device running modem firmware 0x9E: a USB Modem 2413U"))
  }

  @Test func recordsTheBytesOfTheConfigurationReply() throws {
    let note = try #require(try Self.mark(of: "getImConfiguration")["note"] as? String)

    #expect(note.contains("flags byte read 0x40"))
    #expect(note.contains("byte 3 read 0x01"))
  }

  @Test func marksNothingTheModemWasNotAsked() throws {
    for name in ["setImConfiguration", "resetModem", "ledOn", "sendX10", "deleteAllLinkRecord"] {
      #expect(try Self.command(name)["verification"] == nil, "\(name) was never sent")
    }
  }

  @Test func marksTheProfilesIdentityWithTheFirmwareItWasSeenOn() throws {
    let profile = try Self.file("devices/2413U.json")
    let identities = try #require(profile["identities"] as? [[String: Any]])
    let mark = try #require(identities.first?["verification"] as? [String: Any])

    #expect(mark["status"] as? String == "observed")
    #expect(mark["firmware"] as? [String] == ["0x9E"])
  }

  /// A modem can't be asked its engine, so firmware 0x9E stays out of the engine's list.
  @Test func leavesTheEngineToTheFirmwareItsDocumentsGive() throws {
    let profile = try Self.file("devices/2413U.json")
    let engines = try #require(profile["engines"] as? [[String: Any]])
    let firmware = try #require(engines.first?["firmware"] as? [String: [String]])

    #expect(firmware["only"] == ["0x9A", "0x9B"])
  }
}
