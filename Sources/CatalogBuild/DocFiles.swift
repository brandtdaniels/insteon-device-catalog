import Foundation

extension RepositoryRoot {
  /// Each doc the repository shouldn't keep, and each date in one it does.
  ///
  /// A doc says what the repository is now. A report, result, plan or status note goes stale, and
  /// the next contributor can take it for a rule or a fact about a device, so the docs are a
  /// fixed list and none holds a date. Test fixtures and build output are left out.
  public func documentProblems() -> [String] {
    var found: [String] = []
    for path in documentPaths() {
      if path.wholeMatch(of: #/(README|API|CONVENTIONS|AGENTS|CLAUDE)\.md|\.github/pull_request_template\.md|\.agents/skills/[^/]+/SKILL\.md|docs/adr/(README|[0-9]{4}-[a-z0-9-]+)\.md/#) == nil {
        found.append("\(path): remove it; a report, result, plan or status note goes in a pull request or an issue")
        continue
      }
      guard let data = FileManager.default.contents(atPath: url.appendingPathComponent(path).path) else { continue }
      let lines = String(decoding: data, as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: false)
      for (index, line) in lines.enumerated() where line.contains(#/\b20[0-9]{2}-[01][0-9]-[0-3][0-9]\b/#) {
        found.append("\(path):\(index + 1): holds a date; a doc says what the repository is now, not what happened when")
      }
    }
    return found
  }

  /// The files that read as docs, from the repository root, links left out.
  private func documentPaths() -> [String] {
    let skipped: Set<String> = [".git", ".build", ".swiftpm", "SwiftTests", "site"]
    var paths: [String] = []
    var directories = [""]
    while let directory = directories.popLast() {
      let full = directory.isEmpty ? url.path : url.appendingPathComponent(directory).path
      for name in (try? FileManager.default.contentsOfDirectory(atPath: full)) ?? [] {
        let path = directory.isEmpty ? name : "\(directory)/\(name)"
        let type = try? FileManager.default.attributesOfItem(atPath: url.appendingPathComponent(path).path)[.type]
        switch type as? FileAttributeType {
        case .typeDirectory? where !(directory.isEmpty && skipped.contains(name)):
          directories.append(path)
        case .typeRegular? where ["md", "markdown", "rst", "adoc", "txt"].contains((name as NSString).pathExtension.lowercased()):
          paths.append(path)
        default:
          break
        }
      }
    }
    return paths.sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
  }
}
