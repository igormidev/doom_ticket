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
    if CommandLine.arguments.contains("--check-codex") {
      guard await codex.status() == .ready else {
        throw Problem("Check the local Codex subscription login.")
      }
      print("Local CLI reports a ChatGPT login.")
    }
  }
}
