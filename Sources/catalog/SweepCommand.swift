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
      Run it only on a test device. It reads the settings first and writes back the ones it
      changed once every value is sent. A run that stops early keeps them in a .before file beside
      the results and writes them back when it finishes. A setting that can't be read stays as
      the sweep left it. The results hold no address. It records after each value and
      continues where an earlier run stopped.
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

    // Nothing is carried between devices or firmware versions, so each run, a resumed one too,
    // first asks the device what it is. It also lets insteon apply its command set's guards.
    let identity = try send(["device", address, "id", "--json"], echo: false)

    guard identity.status == 0,
      SweepRules.identifies(identity.output, category: category, subcategory: subcategory, firmware: firmware)
    else {
      throw ValidationError("The device didn't report \(category) \(subcategory) firmware \(firmware):\n\(identity.output)")
    }

    let extendedFlags = SweepRules.takesExtendedFlags(
      profile.value, category: category, subcategory: subcategory, firmware: firmware)
    let skipped = SweepRules.skipped(by: skip)
    let items = SweepRules.items(of: space)
    let left = items.filter { !skipped.contains($0.name) && (results[$0.name] == nil || results[$0.name] == "silent") }

    // A run that stops early leaves what it changed, so the settings from before the first run are
    // kept until they're back.
    let kept = file.deletingPathExtension().appendingPathExtension("before")
    let before: String

    if let data = try? Data(contentsOf: kept) {
      before = String(decoding: data, as: UTF8.self)
    } else {
      before = try settings()
      try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try Data(before.utf8).write(to: kept, options: .atomic)
    }

    print("\(left.count) values to send.")

    for item in left {
      var arguments = ["device", address, "send", item.command1, item.command2, "--wait", "1"]

      if let data = item.data {
        arguments += ["--extended"] + data
      } else if item.setsFlags && extendedFlags {
        arguments += ["--extended"]
      }

      var reply = try send(arguments, echo: false)

      // A modem still busy with a device's broadcasts doesn't take the next message.
      for _ in 1...3 where SweepRules.result(status: reply.status, output: reply.output) == nil {
        Thread.sleep(forTimeInterval: 5)
        reply = try send(arguments, echo: false)
      }

      // One lost message isn't the device's silence.
      if SweepRules.result(status: reply.status, output: reply.output) == "silent" {
        reply = try send(arguments, echo: false)
      }

      guard let result = SweepRules.result(status: reply.status, output: reply.output) else {
        throw ValidationError("Stopped at \(item.name): insteon gave no result for it.\n\(reply.output)")
      }

      results[item.name] = result
      try write(results, order: items.map(\.name), to: file)
      print("\(item.name): \(result)")
    }

    try restore(before)
    try FileManager.default.removeItem(at: kept)
    print("Results are in \(path).")
  }

  private func settings() throws -> String {
    let reply = try send(["device", address, "settings", "--advanced", "--json"], echo: false)

    guard reply.status == 0, SweepRules.changedSettings(before: reply.output, after: reply.output) != nil else {
      throw ValidationError("The device's settings can't be read, so a sweep couldn't put them back:\n\(reply.output)")
    }

    return reply.output
  }

  /// Writes back each setting the sweep changed. A setting the device can't be asked for stays as
  /// the sweep left it.
  private func restore(_ before: String) throws {
    var failed: [String] = []

    for setting in SweepRules.changedSettings(before: before, after: try settings()) ?? [] {
      let button = setting.button.map { ["--button", String($0)] } ?? []
      let reply = try send(["device", address, "set", setting.name, setting.value] + button, echo: true)

      if reply.status != 0 { failed.append(setting.name) }
    }

    let left = SweepRules.changedSettings(before: before, after: try settings()) ?? []
    let names = Set(failed + left.map(\.name)).sorted()

    guard names.isEmpty else { throw ValidationError("Not put back: \(names.joined(separator: ", ")).") }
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
