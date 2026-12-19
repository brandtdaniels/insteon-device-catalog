import CatalogBuild
import Foundation
import Testing

/// The rules that keep the workflows pinned and bounded: an action by commit, an image by
/// digest and a time limit on each job.
struct WorkflowRulesTests {
  static let sha = String(repeating: "a", count: 40)
  static let digest = String(repeating: "b", count: 64)

  @Test func passesAPinnedBoundedWorkflow() {
    let text = """
      jobs:
        build:
          runs-on: ubuntu-latest
          timeout-minutes: 30
          container: swift:6.3.3@sha256:\(Self.digest)
          steps:
            - uses: actions/checkout@\(Self.sha) # v4.2.2
            - uses: ./local-action
            - uses: docker://rhysd/actionlint:1.7.12@sha256:\(Self.digest)
      """

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [])
  }

  @Test func failsAnActionByTag() {
    let text = """
      jobs:
        build:
          timeout-minutes: 5
          steps:
            - uses: actions/checkout@v4
      """

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [
      "w.yml:5: actions/checkout@v4: pin the action to a full commit SHA, with its version in a comment"
    ])
  }

  @Test func failsAPinnedActionWithoutItsVersion() {
    let text = """
      jobs:
        build:
          timeout-minutes: 5
          steps:
            - uses: actions/checkout@\(Self.sha)
      """

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [
      "w.yml:5: actions/checkout@\(Self.sha): add the version the SHA is, as a comment such as # v4.4.0"
    ])
  }

  @Test func failsAnImageByTag() {
    let text = """
      jobs:
        build:
          timeout-minutes: 5
          container: swift:6.3.3
          steps:
            - uses: docker://alpine:3
      """

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [
      "w.yml:4: swift:6.3.3: pin the image by digest, as name:tag@sha256:<digest>",
      "w.yml:6: docker://alpine:3: pin the image by digest, as name:tag@sha256:<digest>",
    ])
  }

  @Test func readsAContainerImageOnItsOwnLine() {
    let text = """
      jobs:
        build:
          timeout-minutes: 5
          container:
            image: swift:6.3.3
      """

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [
      "w.yml:5: swift:6.3.3: pin the image by digest, as name:tag@sha256:<digest>"
    ])
  }

  @Test func failsAJobWithoutATimeLimit() {
    let text = """
      on: push
      jobs:
        build:
          runs-on: ubuntu-latest
          steps:
            - run: echo
              timeout-minutes: 5
        deploy:
          timeout-minutes: 15
          runs-on: ubuntu-latest
      """

    // A step's own timeout-minutes isn't the job's.
    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [
      "w.yml:3: job build has no timeout-minutes"
    ])
  }

  @Test func readsAJobsKeyWithACommentOrQuotes() {
    for key in ["jobs: # build and publish", "\"jobs\":", "'jobs': # quoted"] {
      let text = "\(key)\n  build:\n    runs-on: x\n"

      #expect(WorkflowRules.problems(path: "w.yml", text: text) == ["w.yml:2: job build has no timeout-minutes"])
    }
  }

  @Test func readsAWorkflowWithWindowsLineEndings() {
    let text = "jobs:\r\n  build:\r\n    runs-on: x\r\n    steps:\r\n      - uses: actions/checkout@v4\r\n"

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [
      "w.yml:5: actions/checkout@v4: pin the action to a full commit SHA, with its version in a comment",
      "w.yml:2: job build has no timeout-minutes",
    ])
  }

  @Test func leavesAJobThatCallsAReusableWorkflowWithoutATimeLimit() {
    // GitHub refuses timeout-minutes on a job that calls a reusable workflow; the workflow it
    // calls limits its own jobs.
    let text = """
      jobs:
        publish:
          uses: ./.github/workflows/publish.yml
          secrets: inherit
      """

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [])
  }

  @Test func leavesCommentsAndOtherMapsAlone() {
    let text = """
      # uses: actions/checkout@v4
      on:
        push:
          branches: [main]
      jobs:
        build:
          timeout-minutes: 5
      """

    #expect(WorkflowRules.problems(path: "w.yml", text: text) == [])
  }

  @Test func readsEachWorkflowOfTheRepository() throws {
    let repository = try TemporaryRepository()
    try repository.write(".github/workflows/b.yaml", "jobs:\n  b:\n    runs-on: x\n")
    try repository.write(".github/workflows/a.yml", "jobs:\n  a:\n    runs-on: x\n")
    try repository.write(".github/workflows/notes.txt", "jobs:\n  c:\n    runs-on: x\n")

    #expect(try RepositoryRoot(url: repository.url).workflowProblems() == [
      ".github/workflows/a.yml:2: job a has no timeout-minutes",
      ".github/workflows/b.yaml:2: job b has no timeout-minutes",
    ])
  }

  @Test func passesThisRepositorysWorkflows() throws {
    let root = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    #expect(try RepositoryRoot(url: root).workflowProblems() == [])
  }
}
