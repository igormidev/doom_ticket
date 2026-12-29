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

    @MainActor static func exercise(email: String, session: TokenReply) async throws {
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
        let stateFile = file.appendingPathExtension("json")
        defer { try? FileManager.default.removeItem(at: stateFile) }
        let controller = GuardController(hosts: file, file: stateFile) {}
        func exchange(_ update: GuardUpdate, fromWallet: Bool) -> (GuardUpdate?, String) {
            var response: (GuardUpdate?, String) = (nil, "offline")
            controller.exchange(try? JSONEncoder().encode(update), agent: fromWallet,
                                status: fromWallet ? "balance" : "ready") { data, status in
                response = (data.flatMap { try? JSONDecoder().decode(GuardUpdate.self, from: $0) }, status)
            }
            return response
        }
        func blocked() throws -> Bool {
            let names = try String(contentsOf: file, encoding: .utf8)
            guard !names.contains("music.youtube.com") else { throw Problem("Music affected") }
            return names.contains("www.youtube.com")
        }
        let created = try await post("create", ["kind": "api", "title": "Check local policy",
                                                "dailyLimit": 1, "rewardSeconds": 8])
        let pairID = UUID()
        let rules = GuardUpdate(policy: BrowserPolicy(sites: ["youtube.com"], until: nil,
                                                       available: [], language: "pt"),
                                lockedUntil: nil, walletID: pairID)
        guard let id = created.tasks.first?.id, exchange(rules, fromWallet: false).0 != nil,
              try blocked() else { throw Problem("No initial block") }
        let available = try await post("habitCheck", ["taskId": id])
        let initial = WalletLedger(now: available.now, tickets: available.tickets).update(for: rules)
        guard let pass = available.available.first, let published = exchange(initial, fromWallet: false).0,
              try blocked() else { throw Problem("Unpaid access") }
        let server = try WalletServer(directory: URL(fileURLWithPath: "Apple/Mac/Browser"))
        let wallet = WalletCoordinator(server: server) { exchange($0, fromWallet: true) }
        wallet.show(published)
        let base = server.url(site: "youtube.com").deletingLastPathComponent()
        struct Result: Decodable {
            let expires: Int64
            let available: [Int]
            let revision: String
            let error: String?
        }
        func request(_ revision: String? = nil) async throws -> Result {
            var req = URLRequest(url: base.appendingPathComponent(revision == nil ? "wallet.json" : "redeem"))
            if let revision {
                req.httpMethod = "POST"
                req.setValue("http://127.0.0.1:\(base.port!)", forHTTPHeaderField: "Origin")
                req.setValue("same-origin", forHTTPHeaderField: "Sec-Fetch-Site")
                req.setValue(revision, forHTTPHeaderField: "X-Doom-Revision")
                req.setValue("8", forHTTPHeaderField: "X-Doom-Ticket")
            }
            let (data, response) = try await URLSession.shared.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  data.range(of: Data(session.token.utf8)) == nil,
                  data.range(of: Data(pass.id.utf8)) == nil else { throw Problem("Invalid wallet response") }
            return try JSONDecoder().decode(Result.self, from: data)
        }
        let unpaired = try await request()
        guard unpaired.error == "unauthorized", unpaired.available.isEmpty,
              try await request(unpaired.revision).error == "unauthorized",
              try blocked() else { throw Problem("Unpaired wallet had access") }
        wallet.configure(WalletSession(id: pairID, token: session.token))
        let loaded = try await request()
        guard loaded.available == [8], loaded.expires == 0, try blocked() else { throw Problem("Unexpected balance") }
        let paid = try await request(loaded.revision)
        if let error = paid.error { throw Problem("Wallet failed: " + error) }
        let replay = try await request(loaded.revision)
        let active = try await post("state", [:])
        guard paid.expires > Int64(Date().timeIntervalSince1970 * 1000), replay.error == "stale",
              paid.available.isEmpty, active.active(at: active.now)?.id == pass.id,
              try !blocked() else { throw Problem("Pass did not start") }
        wallet.configure(nil)
        let signedOut = try await request()
        guard signedOut.error == "unauthorized", signedOut.expires == 0, signedOut.available.isEmpty
        else { throw Problem("Signed-out wallet exposed the previous session") }
        try await Task.sleep(for: .seconds(9))
        controller.reconcile()
        let expired = try await post("state", [:])
        guard expired.active(at: expired.now) == nil, try blocked() else { throw Problem("Missing block after expiry") }
        print("PASS HTTP wallet, Serverpod redemption without desktop, replay, expiry and Music exception")
    }
}
