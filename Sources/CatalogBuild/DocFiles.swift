import Foundation

extension RepositoryRoot {
  /// Each doc the repository shouldn't keep, and each date in one it does.
  ///
  /// A doc says what the repository is now. A report, result, plan or status note goes stale, and
  /// the next contributor can take it for a rule or a fact about a device, so the docs are a
  /// fixed list and none holds a date written as year, month and day in digits, or a project
  /// objective by its number, which changes as work finishes. Only files git
  /// tracks are read, and test fixtures are left out.
  public func documentProblems() throws(GitError) -> [String] {
    var found: [String] = []
    for path in try ProcessGit(root: url).trackedPaths() where Self.isDocument(path) {
      if path.wholeMatch(of: #/(README|API|CONVENTIONS|AGENTS|CLAUDE)\.md|\.github/pull_request_template\.md|\.agents/skills/[^/]+/SKILL\.md|docs/adr/(README|[0-9]{4}-[a-z0-9-]+)\.md|protocol/README\.md/#) == nil {
        found.append("\(path): remove it; a report, result, plan or status note goes in a pull request or an issue")
        continue
      }
      guard let data = FileManager.default.contents(atPath: url.appendingPathComponent(path).path) else { continue }
      let lines = String(decoding: data, as: UTF8.self).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
      for (index, line) in lines.enumerated() {
        if line.contains(#/\b20[0-9]{2}-[01][0-9]-[0-3][0-9]\b/#) {
          found.append("\(path):\(index + 1): holds a date; a doc says what the repository is now, not what happened when")
        }
        if line.contains(#/(?i)\bobjectives? #?[0-9]/#) {
          found.append("\(path):\(index + 1): names a project objective by its number; say what goes wrong instead")
        }
      }
    }
    return found
  }

  /// Whether a file reads as a doc and isn't a test's fixture.
  private static func isDocument(_ path: String) -> Bool {
    ["md", "markdown", "rst", "adoc", "txt"].contains((path as NSString).pathExtension.lowercased())
      && path.prefixMatch(of: #/SwiftTests/[^/]+/(Fixtures|Golden)//#) == nil
  }
}
