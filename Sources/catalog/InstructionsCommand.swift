import ArgumentParser
import CatalogBuild
import Foundation

/// Fails when instructions for agents are anywhere but `AGENTS.md` and `.agents/skills`.
struct InstructionsCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "instructions",
    abstract: "Check that CLAUDE.md and .claude/skills only point to AGENTS.md and .agents/skills, and print each problem."
  )

  @Option(name: .long, help: "The repository to check.")
  var root: String = "."

  func run() throws {
    let problems = RepositoryRoot(url: URL(fileURLWithPath: root, isDirectory: true)).instructionProblems()

    for problem in problems {
      FileHandle.standardError.write(Data((problem + "\n").utf8))
    }
    guard problems.isEmpty else { throw ExitCode.failure }

    print("The instructions for agents are in AGENTS.md and .agents/skills.")
  }
}
