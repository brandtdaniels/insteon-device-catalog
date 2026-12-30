import ArgumentParser
import CatalogBuild
import Foundation

/// Fails on a doc the repository shouldn't keep, such as a dated report or a status note.
struct DocsCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "docs",
    abstract: "Check that the docs are the ones the repository keeps and hold no date, and print each problem."
  )

  @Option(name: .long, help: "The repository to check.")
  var root: String = "."

  func run() throws {
    let problems = try RepositoryRoot(url: URL(fileURLWithPath: root, isDirectory: true)).documentProblems()

    for problem in problems {
      FileHandle.standardError.write(Data((problem + "\n").utf8))
    }
    guard problems.isEmpty else { throw ExitCode.failure }

    print("The docs say what the repository is now.")
  }
}
