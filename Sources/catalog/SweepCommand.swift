import ArgumentParser
import CatalogBuild
import CatalogJSON
import CatalogRules
import Foundation

/// Sends a device every value of the command space that isn't skipped, through the `insteon`
/// command, and records what came back.
struct SweepCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "sweep",
    abstract: "Send a bench device every value of the command space that testing/skip.json doesn't name.",
    discussion: """
      Run it only on a test device. Values it sends can change settings: compare the settings it
      prints before and after, and put back what changed. The results hold no address. It records
      after each value and continues where an earlier run stopped.
      """
  )

  @Option(help: "The device's address. It's passed to insteon and written nowhere.")
  var address: String

  @Option(help: "The model, as its profile names it.")
  var model: String

  @Option(help: "The category the device reported, such as 0x02.")
  var category: String

  @Option(help: "The subcategory the device reported, such as 0x38.")
  var subcategory: String

  @Option(help: "The firmware version the device reported, such as 0x42.")
  var firmware: String

  @Option(help: "The insteon command to send with.")
  var insteon: String = "insteon"

  @Option(help: "The repository that holds testing/.")
  var root: String = "."

  func run() throws {
    let repository = RepositoryRoot(url: URL(fileURLWithPath: root, isDirectory: true))

    guard let (space, skip) = try repository.sweepDefinition() else {
      throw ValidationError("\(root) has no testing/command-space.json.")
    }

    guard let profile = try repository.deviceFiles().first(where: { $0.stem == model }) else {
      throw ValidationError("There is no devices/\(model).json.")
    }

    let path = repository.sweepPath(model: model, category: category, subcategory: subcategory, firmware: firmware)
    let file = repository.url.appendingPathComponent(path)
    var results: [String: String] = [:]

    if let data = try? Data(contentsOf: file),
      case .object(let members) = try JSONParser.parse([UInt8](data)),
      case .object(let earlier)? = members.first(where: { $0.key == "results" })?.value
    {
      for member in earlier {
        if case .string(let result) = member.value { results[member.key] = result }
      }
    }

    // An i2CS device takes Set Operating Flags only as an extended message with a checksum.
    let extendedFlags = profile.value.canListEngine("i2cs", category: category, subcategory: subcategory)
    let skipped = SweepRules.skipped(by: skip)
    let items = SweepRules.items(of: space)
    let left = items.filter { !skipped.contains($0.name) && results[$0.name] == nil }

    print("Settings before:")
    _ = try send(["device", address, "settings", "--advanced"], echo: true)
    print("\(left.count) values to send.")

    for item in left {
      var arguments = ["device", address, "send", item.command1, item.command2, "--wait", "1"]

      if let data = item.data {
        arguments += ["--extended"] + data
      } else if item.setsFlags && extendedFlags {
        arguments += ["--extended"]
      }

      let reply = try send(arguments, echo: false)

      guard let result = SweepRules.result(status: reply.status, output: reply.output) else {
        throw ValidationError("Stopped at \(item.name): insteon gave no result for it.\n\(reply.output)")
      }

      results[item.name] = result
      try write(results, order: items.map(\.name), to: file)
      print("\(item.name): \(result)")
    }

    print("Settings after:")
    _ = try send(["device", address, "settings", "--advanced"], echo: true)
    print("Results are in \(path).")
  }

  private func send(_ arguments: [String], echo: Bool) throws -> (status: Int32, output: String) {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [insteon] + arguments
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()

    if echo { print(output, terminator: "") }

    return (process.terminationStatus, output)
  }

  private func write(_ results: [String: String], order: [String], to file: URL) throws {
    let lines = order.compactMap { name in results[name].map { "    \"\(name)\": \"\($0)\"" } }
    let text = """
      {
        "category": "\(category)",
        "subcategory": "\(subcategory)",
        "firmware": "\(firmware)",
        "results": {
      \(lines.joined(separator: ",\n"))
        }
      }

      """

    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file, options: .atomic)
  }
}

extension JSONValue {
  /// Whether a profile's engines give an identity this engine.
  fileprivate func canListEngine(_ engine: String, category: String, subcategory: String) -> Bool {
    guard case .object(let members) = self, case .array(let engines)? = members.first(where: { $0.key == "engines" })?.value else {
      return false
    }

    return engines.contains { entry in
      guard case .object(let fields) = entry else { return false }

      let values = Dictionary(
        fields.compactMap { field in if case .string(let text) = field.value { (field.key, text) } else { nil } },
        uniquingKeysWith: { first, _ in first })

      return values["engine"] == engine && values["category"] == category && values["subcategory"] == subcategory
    }
  }
}
