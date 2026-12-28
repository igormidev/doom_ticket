import Foundation

@main enum ReviewerLogin {
  static func main() async throws {
    let codex = Reviewer(provider: "codex", model: "", effort: "medium", fast: false)
    let claude = Reviewer(provider: "claude", model: "", effort: "medium", fast: false)
    precondition(codex.loginStatus(Data("Logged in using ChatGPT\n".utf8)) == .ready)
    precondition(
      codex.loginStatus(Data("Logged in using an API key".utf8)) == .subscriptionRequired)
    precondition(codex.loginStatus(Data()) != .ready)
    precondition(claude.loginStatus(Data(#"{"loggedIn":false}"#.utf8)) == .loggedOut)
    precondition(
      claude.loginStatus(Data(#"{"loggedIn":true,"authMethod":"claude.ai"}"#.utf8)) == .ready)
    for method in ["api_key", "api_key_helper", "third_party", "unknown"] {
      let data = try JSONSerialization.data(withJSONObject: [
        "loggedIn": true, "authMethod": method,
      ])
      precondition(claude.loginStatus(data) == .subscriptionRequired)
    }
    print("Subscription login checks passed.")
    try verifyTaskInputs(codex)
    if CommandLine.arguments.contains("--check-codex") {
      guard await codex.status() == .ready else {
        throw Problem("Check the local Codex subscription login.")
      }
      print("Local CLI reports a ChatGPT login.")
    }
  }

  static func verifyTaskInputs(_ reviewer: Reviewer) throws {
    let submission = Lease(
      reviewId: "private-review-id", lease: "private-lease", image: nil,
      title: "Write a haiku", description: "Three lines", question: "Is it about rainfall?",
      kind: "planner", evidence: "Puddles at the door…", seconds: 0)
    let text = try reviewer.taskRequest(submission)
    precondition(text.images.isEmpty && text.prompt.contains("Puddles at the door"))
    precondition(!text.prompt.contains("private-review-id") && !text.prompt.contains("private-lease"))
    for (kind, evidence, seconds) in [
      ("planner", " ", 0), ("planner", "\n", 60), ("photo", "Text only", 0),
      ("planner", "Session log", 61), ("planner", "Session log", 86460),
    ] {
      var invalid = submission
      invalid.kind = kind
      invalid.evidence = evidence
      invalid.seconds = seconds
      precondition((try? reviewer.taskRequest(invalid)) == nil)
    }
    let bytes = Data([1, 2, 3])
    let screenshot = Lease(
      reviewId: nil, lease: nil, image: bytes.base64EncodedString(), title: "French",
      description: "Vocabulary", question: "Was the session completed?", kind: "planner",
      seconds: 1200)
    let timed = try reviewer.taskRequest(screenshot)
    precondition(timed.images == [bytes] && timed.prompt.contains("20 minutes"))
    precondition(!timed.prompt.contains("webcam"))
    var session = screenshot
    session.evidence = "French vocabulary 13:10–13:30, 25 cards reviewed"
    let combined = try reviewer.taskRequest(session)
    precondition(combined.images == [bytes] && combined.prompt.contains("25 cards reviewed"))
    let log = try reviewer.taskRequest(Lease(
      reviewId: nil, lease: nil, image: nil, title: session.title, description: session.description,
      question: "Is there a written log of the session?", kind: "planner",
      evidence: session.evidence, seconds: session.seconds))
    precondition(log.images.isEmpty && log.prompt.contains("20 minutes"))
    precondition(log.prompt.contains("25 cards reviewed") && log.prompt.contains("text alone"))
    precondition(log.prompt.contains("written log of the session"))
    for (kind, status, image, visible) in [
      ("planner", "pending", true, true), ("planner", "running", false, false),
      ("planner", "error", true, true), ("planner", "rejected", true, false),
      ("planner", "approved", true, false), ("photo", "pending", false, true),
    ] {
      let row = Review(
        id: "test", taskId: "test", kind: kind, platform: "ios", status: status,
        createdAt: Date(), message: nil, logPath: nil, model: nil, seconds: nil, hasImage: image)
      precondition(row.hasPhoto == visible)
    }
    print("Task evidence checks passed.")
  }
}
