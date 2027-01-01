import CatalogBuild
import Foundation
import Testing

/// A doc says what the repository is now, so a dated report or a status note has no file here.
struct DocFilesTests {
  static func problems(in repository: TemporaryRepository) throws -> [String] {
    try repository.git("add", "--all")
    return try RepositoryRoot(url: repository.url).documentProblems()
  }

  @Test func passesTheDocsTheRepositoryKeeps() throws {
    let repository = try TemporaryRepository()
    for path in [
      "README.md", "API.md", "CONVENTIONS.md", "AGENTS.md", "CLAUDE.md", ".github/pull_request_template.md",
      ".agents/skills/sample/SKILL.md", "docs/adr/README.md", "docs/adr/0001-static-files.md", "protocol/README.md"
    ] {
      try repository.write(path, "# Kept\n")
    }

    #expect(try Self.problems(in: repository) == [])
  }

  @Test(arguments: ["REPORT.md", "docs/status.md", "docs/adr/notes.md", "bench/results.txt", "PLAN.markdown"])
  func failsAnyOtherDoc(path: String) throws {
    let repository = try TemporaryRepository()
    try repository.write(path, "# Run\n")

    #expect(try Self.problems(in: repository) == [
      "\(path): remove it; a report, result, plan or status note goes in a pull request or an issue"
    ])
  }

  @Test func failsADateInADoc() throws {
    let repository = try TemporaryRepository()
    try repository.write("README.md", "# Here\n\nRun on 2030-01-02.\n")

    #expect(try Self.problems(in: repository) == [
      "README.md:3: holds a date; a doc says what the repository is now, not what happened when"
    ])
  }

  @Test(arguments: ["Objective 3", "objective 3", "Objective #3"])
  func failsAnObjectiveNamedByItsNumber(name: String) throws {
    let repository = try TemporaryRepository()
    try repository.write("README.md", "This serves \(name).\n")

    #expect(try Self.problems(in: repository) == ["README.md:1: names a project objective by its number; say what goes wrong instead"])
  }

  @Test func passesATimestampInAnExample() throws {
    let repository = try TemporaryRepository()
    try repository.write("API.md", "\"built\": \"2030-01-02T03:04:05Z\"\n")

    #expect(try Self.problems(in: repository) == [])
  }

  @Test(arguments: ["SwiftTests/SiteTests/Fixtures/REPORT.md", "SwiftTests/IngestTests/Golden/report.md"])
  func leavesOutFixtures(path: String) throws {
    let repository = try TemporaryRepository()
    try repository.write(path, "2030-01-02\n")

    #expect(try Self.problems(in: repository) == [])
  }

  @Test func leavesOutAFileGitDoesNotTrack() throws {
    let repository = try TemporaryRepository()
    try repository.write("report.md", "2030-01-02\n")

    #expect(try RepositoryRoot(url: repository.url).documentProblems() == [])
  }

  @Test func countsLinesThatEndInCarriageReturnAndLineFeed() throws {
    let repository = try TemporaryRepository()
    try repository.write("README.md", "# Here\r\n\r\nRun on 2030-01-02.\r\n")

    #expect(try Self.problems(in: repository) == [
      "README.md:3: holds a date; a doc says what the repository is now, not what happened when"
    ])
  }

  @Test func failsADirectoryThatIsNotARepository() throws {
    #expect(throws: GitError.self) {
      try RepositoryRoot(url: URL(fileURLWithPath: "/no/such/directory")).documentProblems()
    }
  }
}
