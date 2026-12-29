import Foundation

/// Opt-in live regression with a new identity and a private hosts fixture.
/// Cannot read or modify an installed account, system rules or the browser.
@main
struct Cloud {
    static func main() async throws {
        let email = "guard-" + UUID().uuidString.lowercased() + "@example.com"
        let session: TokenReply = try await API.post("register", [
            "email": email, "password": UUID().uuidString, "timezone": "America/Sao_Paulo"
        ])
        var failure: Error?
        do { try await exercise(email: email, session: session) } catch { failure = error }
        let _: Empty = try await API.post("delete", ["confirm": true], token: session.token)
        print("PASS disposable account removed")
        if let failure { throw failure }
    }

    static func exercise(email: String, session: TokenReply) async throws {
        func post(_ route: String, _ params: [String: Any]) async throws -> Snapshot {
            var payload = params
            payload["requestId"] = UUID().uuidString
            let state: Snapshot = try await API.post(route, payload, token: session.token)
            guard state.email == email else { throw Problem("Unexpected account") }
            return state
        }
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data("# sample\n".utf8).write(to: file, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: file) }
        let hosts = Hosts(url: file)
        func apply(_ state: Snapshot) throws -> Bool {
            let policy = BrowserPolicy(sites: ["youtube.com"], until: state.active(at: state.now)?.expiresAt,
                                       available: state.available.map(\.seconds), language: "pt")
            let rules = try Enforcement(GuardUpdate(policy: policy, lockedUntil: nil), date: state.now)
            try hosts.apply(domains: rules.blockedDomains)
            let names = try String(contentsOf: file, encoding: .utf8)
            guard !names.contains("music.youtube.com") else { throw Problem("Music affected") }
            return names.contains("www.youtube.com")
        }
        let created = try await post("create", ["kind": "api", "title": "Check local policy",
                                                "dailyLimit": 1, "rewardSeconds": 8])
        guard let id = created.tasks.first?.id, try apply(created) else { throw Problem("No initial block") }
        let available = try await post("habitCheck", ["taskId": id])
        guard let pass = available.available.first, try apply(available) else { throw Problem("Unpaid access") }
        let active = try await post("use", ["ticketId": pass.id])
        guard try !apply(active) else { throw Problem("Pass did not start") }
        try await Task.sleep(for: .seconds(9))
        let expired = try await post("state", [:])
        guard try apply(expired) else { throw Problem("Missing block after expiry") }
        print("PASS Serverpod Mac pass, unspent balance, redemption and expiry in isolated hosts fixture")
    }
}
