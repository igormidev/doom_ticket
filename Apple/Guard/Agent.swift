import AppKit

/// Runs in the signed-in user's GUI session. Cannot change firewall rules
/// or grant access. A crashed or absent UI must not lengthen a pass.
@MainActor
private final class Agent {
    private let channel = GuardChannel(agent: true)
    private let tabs = HeliumTabs()
    private let server: WalletServer
    private var rules: Enforcement?
    private var waiting = false

    init() throws {
        guard let assets = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
        server = try WalletServer(directory: assets.appending(path: "Browser"))
    }

    func tick() {
        if !waiting {
            waiting = true
            channel.exchange(nil, status: tabs.status) { [weak self] update, result in
                guard let self else { return }
                waiting = false
                if result == "authorize" { tabs.requestAccess() }
                guard let update, rules?.state != update else { return }
                rules = try? Enforcement(update)
                rules?.expire()
                if let rules { server.update(rules.state.policy) }
            }
        }
        if rules?.expire() == true, let rules { server.update(rules.state.policy) }
        guard let policy = rules?.state.policy else { return }
        tabs.check(sites: policy.sites, blocked: policy.expires == 0, wallet: server.url(site:))
    }
}

@main
struct GuardAgent {
    @MainActor static func main() throws {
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
