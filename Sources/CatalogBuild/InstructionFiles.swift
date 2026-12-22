import Foundation

extension RepositoryRoot {
  /// Each way the instructions for agents stray from the files any agent reads.
  ///
  /// The instructions are in `AGENTS.md` and the skills in `.agents/skills`. Claude Code reads
  /// `CLAUDE.md` and `.claude/skills`, so those only point there: `CLAUDE.md` is the one line
  /// `@AGENTS.md`, and `.claude/skills` holds one relative link to each skill and nothing else.
  public func instructionProblems() -> [String] {
    var found: [String] = []

    let instructions = text("AGENTS.md")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if instructions.isEmpty || isLink("AGENTS.md") {
      found.append("AGENTS.md: the instructions for agents go in this file, and it is missing, empty or a link")
    }
    if isLink("CLAUDE.md") || text("CLAUDE.md") != "@AGENTS.md\n" {
      found.append("CLAUDE.md: hold only the line @AGENTS.md; instructions go in AGENTS.md")
    }
    for path in [".claude/CLAUDE.md", "CLAUDE.local.md"] where exists(path) {
      found.append("\(path): remove it; instructions go in AGENTS.md")
    }

    if isLink(".agents/skills") {
      found.append(".agents/skills: make it a directory; the skills themselves go here")
    }
    let skills = names(in: ".agents/skills")
    for skill in skills {
      let path = ".agents/skills/\(skill)"
      if isLink(path) || isLink("\(path)/SKILL.md") || text("\(path)/SKILL.md") == nil {
        found.append("\(path): a skill is a directory with its own SKILL.md")
      }
      if !exists(".claude/skills/\(skill)") {
        found.append(".claude/skills/\(skill): link it to \(Self.linkTarget(skill))")
      }
    }

    if isLink(".claude/skills") {
      found.append(".claude/skills: make it a directory with a link to each skill in .agents/skills")
    } else {
      for name in names(in: ".claude/skills") {
        let path = ".claude/skills/\(name)"
        if !skills.contains(name) {
          found.append("\(path): remove it; a skill goes in .agents/skills, and there is none of this name")
        } else if destination(path) != Self.linkTarget(name) {
          found.append("\(path): link it to \(Self.linkTarget(name)); the skill goes in .agents/skills")
        }
      }
    }
    return found
  }

  /// What the entry for a skill in `.claude/skills` links to.
  private static func linkTarget(_ skill: String) -> String {
    "../../.agents/skills/\(skill)"
  }

  private func names(in directory: String) -> [String] {
    ((try? FileManager.default.contentsOfDirectory(atPath: url.appendingPathComponent(directory).path)) ?? [])
      .filter { $0 != ".DS_Store" }
      .sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
  }

  private func text(_ path: String) -> String? {
    FileManager.default.contents(atPath: url.appendingPathComponent(path).path).map { String(decoding: $0, as: UTF8.self) }
  }

  /// Where a symbolic link points, as written, or `nil` for anything else.
  private func destination(_ path: String) -> String? {
    try? FileManager.default.destinationOfSymbolicLink(atPath: url.appendingPathComponent(path).path)
  }

  private func isLink(_ path: String) -> Bool {
    destination(path) != nil
  }

  /// Whether there is anything at the path, a broken link included.
  private func exists(_ path: String) -> Bool {
    isLink(path) || FileManager.default.fileExists(atPath: url.appendingPathComponent(path).path)
  }
}
