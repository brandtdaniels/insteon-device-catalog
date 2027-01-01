import CatalogBuild
import Foundation
import Testing

/// The instructions for agents live in `AGENTS.md` and `.agents/skills`; `CLAUDE.md` and
/// `.claude/skills` only point there.
struct InstructionFilesTests {
  /// A repository that passes, with one skill named `sample`.
  static func passingRepository() throws -> TemporaryRepository {
    let repository = try TemporaryRepository()
    try repository.write("AGENTS.md", "# Working here\n")
    try repository.write("CLAUDE.md", "@AGENTS.md\n")
    try repository.write(".agents/skills/sample/SKILL.md", "# Sample\n")
    try link(".claude/skills/sample", to: "../../.agents/skills/sample", in: repository)
    return repository
  }

  static func link(_ path: String, to destination: String, in repository: TemporaryRepository) throws {
    let url = repository.url.appendingPathComponent(path)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(atPath: url.path, withDestinationPath: destination)
  }

  static func problems(in repository: TemporaryRepository) -> [String] {
    RepositoryRoot(url: repository.url).instructionProblems()
  }

  @Test func passesPointersToTheInstructions() throws {
    #expect(Self.problems(in: try Self.passingRepository()) == [])
  }

  @Test(arguments: ["@AGENTS.md\n\nAlso do this.\n", "Read AGENTS.md.\n", "", "@AGENTS.md"])
  func failsAClaudeFileThatIsNotOnlyThePointer(text: String) throws {
    let repository = try Self.passingRepository()
    try repository.write("CLAUDE.md", text)

    #expect(Self.problems(in: repository) == ["CLAUDE.md: hold only the line @AGENTS.md; instructions go in AGENTS.md"])
  }

  @Test func failsAMissingClaudeFile() throws {
    let repository = try Self.passingRepository()
    try repository.remove("CLAUDE.md")

    #expect(Self.problems(in: repository) == ["CLAUDE.md: hold only the line @AGENTS.md; instructions go in AGENTS.md"])
  }

  @Test(arguments: [
    "Ask Robin first.", "The plug 1A.2B.3C is the test one.", "See /Users/robin/bench.", "Records go in `~/bench`.", "Write to robin@example.com."
  ])
  func failsAPersonHomeOrDevice(line: String) throws {
    let repository = try Self.passingRepository()
    try repository.commit("Start")
    try repository.git("commit", "--quiet", "--amend", "--no-edit", "--author", "Robin Example <robin@example.com>")
    try repository.write("docs/adr/0001-a.md", "# Rule\n\(line)\n")

    let problems = Self.problems(in: repository)
    #expect(problems.count == 1)
    #expect(problems.first?.hasPrefix("docs/adr/0001-a.md:2: holds") == true)
  }

  @Test(arguments: [".claude/CLAUDE.md", "CLAUDE.local.md"])
  func failsInstructionsInAnotherClaudeFile(path: String) throws {
    let repository = try Self.passingRepository()
    try repository.write(path, "Also do this.\n")

    #expect(Self.problems(in: repository) == ["\(path): remove it; instructions go in AGENTS.md"])
  }

  @Test func failsEmptyInstructions() throws {
    let repository = try Self.passingRepository()
    try repository.write("AGENTS.md", "\n")

    #expect(Self.problems(in: repository) == [
      "AGENTS.md: the instructions for agents go in this file, and it is missing, empty or a link"
    ])
  }

  @Test func failsASkillWrittenInTheClaudeDirectory() throws {
    let repository = try Self.passingRepository()
    try repository.write(".claude/skills/other/SKILL.md", "# Other\n")

    #expect(Self.problems(in: repository) == [
      ".claude/skills/other: remove it; a skill goes in .agents/skills, and there is none of this name"
    ])
  }

  @Test func failsACopyOfASkill() throws {
    let repository = try Self.passingRepository()
    try repository.remove(".claude/skills/sample")
    try repository.write(".claude/skills/sample/SKILL.md", "# Sample\n")

    #expect(Self.problems(in: repository) == [
      ".claude/skills/sample: link it to ../../.agents/skills/sample; the skill goes in .agents/skills"
    ])
  }

  @Test func failsALinkToSomewhereElse() throws {
    let repository = try Self.passingRepository()
    try repository.remove(".claude/skills/sample")
    try Self.link(".claude/skills/sample", to: "/elsewhere/sample", in: repository)

    #expect(Self.problems(in: repository) == [
      ".claude/skills/sample: link it to ../../.agents/skills/sample; the skill goes in .agents/skills"
    ])
  }

  @Test func failsASkillWithNoLink() throws {
    let repository = try Self.passingRepository()
    try repository.remove(".claude/skills/sample")

    #expect(Self.problems(in: repository) == [".claude/skills/sample: link it to ../../.agents/skills/sample"])
  }

  @Test func failsASkillWithoutItsFile() throws {
    let repository = try Self.passingRepository()
    try repository.move(".agents/skills/sample/SKILL.md", to: ".agents/skills/sample/notes.md")

    #expect(Self.problems(in: repository) == [".agents/skills/sample: a skill is a directory with its own SKILL.md"])
  }

  @Test func passesThisRepositorysInstructions() {
    #expect(RepositoryRoot(url: CatalogRepository.url).instructionProblems() == [])
  }
}
