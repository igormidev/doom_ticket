import AppKit

/// Runs in the signed-in user's GUI session. Only the daemon edits hosts.
/// A crashed or absent UI must not lengthen a pass.
@MainActor
private final class Agent {
    private let channel = GuardChannel(agent: true)
    private let tabs = HeliumTabs()
    private let server: WalletServer
    private let menu = MenuCountdown()
    private let store = WalletSessionStore()
    private lazy var wallet = WalletCoordinator(server: server) { [weak self] update in
        guard let self else { return (nil, "offline") }
        return await withCheckedContinuation { continuation in
            self.channel.exchange(update, status: "balance") { [weak self] current, result in
                if let current { self?.accept(current) }
                continuation.resume(returning: (current, result))
            }
        }
    }
    private var rules: Enforcement?
    private var waiting = false

    init() throws {
        guard let assets = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
        server = try WalletServer(directory: assets.appending(path: "Browser"))
        wallet.configure(store.load())
        wallet.revoked = { [weak self] in _ = self?.store.clear() }
        store.onChange = { [weak self] session in self?.wallet.configure(session) }
        store.start()
    }

    private func accept(_ update: GuardUpdate) {
        guard rules?.state != update else { return }
        rules = try? Enforcement(update)
        rules?.expire()
        if let rules {
            wallet.show(rules.state)
            menu.update(rules.state.policy.expires)
        }
    }

    func tick() {
        if !waiting {
            waiting = true
            channel.exchange(nil, status: tabs.status) { [weak self] update, result in
                guard let self else { return }
                waiting = false
                if result == "authorize" { tabs.requestAccess() }
                if let update { accept(update) }
            }
        }
        if rules?.expire() == true, let rules { wallet.show(rules.state) }
        guard let policy = rules?.state.policy else { return }
        menu.update(policy.expires)
        tabs.check(sites: policy.sites, blocked: policy.expires == 0, wallet: server.url(site:))
    }
}

@main
struct GuardAgent {
    @MainActor static func main() throws {
        if CommandLine.arguments.dropFirst() == ["--clear-session"] {
            exit(WalletSessionStore().clear() ? 0 : 1)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let agent = try Agent()
        let timer = Timer(timeInterval: 0.55, repeats: true) { _ in
            MainActor.assumeIsolated { agent.tick() }
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        agent.tick()
        app.run()
    }
}
