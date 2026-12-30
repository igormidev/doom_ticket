import Foundation

/// Disposable Guard used by browser.cjs. No installed agent, accounts or rules.
@main
struct WalletFixture {
    @MainActor static func main() async throws {
        let server = try WalletServer(directory: URL(fileURLWithPath: CommandLine.arguments[1]))
        while let line = await Task.detached(operation: { readLine() }).value {
            let p = try JSONDecoder().decode(BrowserPolicy.self, from: Data(line.utf8))
            server.update(p)
            server.redeem = { [weak server] _, choice in
                var left = p.available
                if !choice.bonus, let i = left.firstIndex(of: choice.seconds) { left.remove(at: i) }
                let fresh = BrowserPolicy(sites: p.sites, until: Date().addingTimeInterval(8),
                                          available: left, language: p.language,
                                          bonusSeconds: choice.bonus ? nil : p.bonusSeconds,
                                          bonusPaused: !choice.bonus && p.canResumeBonus)
                server?.update(fresh)
                return nil
            }
            print(server.url(site: "video.test").absoluteString)
            fflush(stdout)
        }
    }
}
