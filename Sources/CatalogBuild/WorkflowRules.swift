import Foundation

/// The rules that keep the GitHub Actions workflows pinned and bounded, since the workflow that
/// builds the catalog also publishes it.
///
/// A tag such as `actions/checkout@v4` or `swift:6.3.3` can be moved to point at other code, so:
///
/// - each `uses:` names an action by a full 40-digit commit SHA, followed by a comment with the
///   version it is, such as `actions/checkout@<sha> # v4.2.2`; a local action, `./...`, is fine;
/// - each `docker://` action, `container:` or `image:` names its image by digest,
///   `name:tag@sha256:<64 digits>`;
/// - and each job sets `timeout-minutes`, so a job that hangs fails in minutes rather than after
///   GitHub's six-hour limit; a job that calls a reusable workflow can't, and the workflow it
///   calls limits its own jobs.
///
/// A workflow is read line by line rather than as YAML, and each problem names its file and line.
public enum WorkflowRules {
  /// Each line of the workflow that breaks a rule, as `path:line: problem`.
  public static func problems(path: String, text: String) -> [String] {
    // A CRLF ending is one Character in Swift, so split on any newline rather than on "\n".
    let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
    var found: [String] = []

    for (offset, line) in lines.enumerated() {
      let number = offset + 1
      if line.trimmingCharacters(in: .whitespaces).hasPrefix("#") {
        continue
      }

      if let match = line.wholeMatch(of: usesLine) {
        let value = unquoted(match.output.value)
        let comment = match.output.comment.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
        if value.hasPrefix("./") {
          // A local action is part of the repository.
        } else if value.hasPrefix("docker://") {
          if value.firstMatch(of: pinnedImage) == nil {
            found.append("\(path):\(number): \(value): \(pinImage)")
          }
        } else if value.wholeMatch(of: pinnedAction) == nil {
          found.append("\(path):\(number): \(value): pin the action to a full commit SHA, with its version in a comment")
        } else if comment.prefixMatch(of: versionComment) == nil {
          found.append("\(path):\(number): \(value): add the version the SHA is, as a comment such as # v4.4.0")
        }
        continue
      }

      if let match = line.prefixMatch(of: imageLine) {
        let value = unquoted(match.output.value)
        // `container:` on its own line has its image on the next, which is read then.
        if !value.isEmpty, !value.hasPrefix("${{"), value.firstMatch(of: pinnedImage) == nil {
          found.append("\(path):\(number): \(value): \(pinImage)")
        }
      }
    }

    return found + jobsWithoutTimeouts(path: path, lines: lines)
  }

  /// Each job in the workflow's `jobs:` map that doesn't set its own `timeout-minutes`, leaving
  /// out a job that calls a reusable workflow with its own `uses:`.
  static func jobsWithoutTimeouts(path: String, lines: [String]) -> [String] {
    var found: [String] = []
    var inJobs = false
    var jobIndent: Int?
    var job: (name: String, line: Int, keyIndent: Int?, hasTimeout: Bool, callsWorkflow: Bool)?

    func finish() {
      if let job, !job.hasTimeout, !job.callsWorkflow {
        found.append("\(path):\(job.line): job \(job.name) has no timeout-minutes")
      }
    }

    for (offset, line) in lines.enumerated() {
      let stripped = line.trimmingCharacters(in: .whitespaces)
      if stripped.isEmpty || stripped.hasPrefix("#") {
        continue
      }
      let indent = line.prefix { $0 == " " }.count

      if indent == 0 {
        finish()
        job = nil
        inJobs = stripped.wholeMatch(of: jobsKey) != nil
        continue
      }
      guard inJobs else { continue }

      if jobIndent == nil {
        jobIndent = indent
      }
      if indent == jobIndent {
        finish()
        job = (String(stripped.dropLast(stripped.hasSuffix(":") ? 1 : 0)), offset + 1, nil, false, false)
        continue
      }
      guard var current = job else { continue }

      // The job's own keys are at the indentation of its first key; a step's keys are deeper.
      if current.keyIndent == nil {
        current.keyIndent = indent
      }
      if indent == current.keyIndent, stripped.prefixMatch(of: timeoutKey) != nil {
        current.hasTimeout = true
      }
      if indent == current.keyIndent, stripped.prefixMatch(of: usesKey) != nil {
        current.callsWorkflow = true
      }
      job = current
    }
    finish()

    return found
  }

  private static let pinImage = "pin the image by digest, as name:tag@sha256:<digest>"

  private static func unquoted(_ value: Substring) -> String {
    value.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "'\""))
  }

  nonisolated(unsafe) private static let usesLine = #/\s*(?:-\s+)?uses:\s*(?<value>[^\s#]+)\s*(?<comment>#.*)?/#
  nonisolated(unsafe) private static let imageLine = #/\s*(?:-\s+)?(?:container|image):\s*(?<value>[^\s#]*)/#
  nonisolated(unsafe) private static let pinnedAction = #/[\w.\-]+/[\w./\-]+@[0-9a-f]{40}/#
  nonisolated(unsafe) private static let versionComment = #/#\s*v?\d+(?:\.\d+)*(?!\w)/#
  nonisolated(unsafe) private static let pinnedImage = #/@sha256:[0-9a-f]{64}$/#
  nonisolated(unsafe) private static let timeoutKey = #/timeout-minutes:\s*\S/#
  nonisolated(unsafe) private static let usesKey = #/uses:\s*\S/#
  nonisolated(unsafe) private static let jobsKey = #/["']?jobs["']?:\s*(?:#.*)?/#
}

extension RepositoryRoot {
  /// Each problem in the `.yml` and `.yaml` files of `.github/workflows`, in file name order.
  public func workflowProblems() throws(RepositoryError) -> [String] {
    let directory = url.appendingPathComponent(".github").appendingPathComponent("workflows")
    let names = ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [])
      .filter { $0.hasSuffix(".yml") || $0.hasSuffix(".yaml") }
      .sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }

    var found: [String] = []
    for name in names {
      let path = ".github/workflows/\(name)"
      guard let data = FileManager.default.contents(atPath: directory.appendingPathComponent(name).path) else {
        throw .unreadable(file: path, reason: "the file can't be read")
      }
      found += WorkflowRules.problems(path: path, text: String(decoding: data, as: UTF8.self))
    }
    return found
  }
}
