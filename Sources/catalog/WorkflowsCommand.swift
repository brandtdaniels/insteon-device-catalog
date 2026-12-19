import ArgumentParser
import CatalogBuild
import Foundation

/// Fails when a workflow runs an action or image that isn't pinned, or a job without a time limit.
struct WorkflowsCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "workflows",
    abstract: "Check that the workflows pin their actions and images and limit their jobs, and print each problem."
  )

  @Option(name: .long, help: "The repository to check.")
  var root: String = "."

  func run() throws {
    let repository = RepositoryRoot(url: URL(fileURLWithPath: root, isDirectory: true))
    let problems: [String]
    do {
      problems = try repository.workflowProblems()
    } catch {
      FileHandle.standardError.write(Data((error.description + "\n").utf8))
      throw ExitCode.failure
    }

    for problem in problems {
      FileHandle.standardError.write(Data((problem + "\n").utf8))
    }
    guard problems.isEmpty else { throw ExitCode.failure }

    print("Every action and image is pinned, and every job has a time limit.")
  }
}
