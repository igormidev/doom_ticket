import Foundation

/// Disposable Guard used by browser.cjs. No installed agent, accounts or rules.
@main
struct WalletFixture {
    @MainActor static func main() throws {
        let server = try WalletServer(directory: URL(fileURLWithPath: CommandLine.arguments[1]))
        while let line = readLine() {
            let policy = try JSONDecoder().decode(BrowserPolicy.self, from: Data(line.utf8))
            server.update(policy)
            print(server.url(site: "video.test").absoluteString)
            fflush(stdout)
        }
    }
}
