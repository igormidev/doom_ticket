import Foundation

/// Only this process has privileges. No browser events, HTTP listener or
/// user-supplied paths. All writes are to a fixed state file and hosts.
final class GuardController {
    let queue = DispatchQueue(label: "DoomTicket.Guard")
    private let hosts: Hosts
    private let file: URL
    private let refresh: () -> Void
    private var rules: Enforcement?
    private var agentStatus = "offline"
    private var requestUntil = ContinuousClock.now
    private var lastSeen: ContinuousClock.Instant?
    private var lastCheck = ContinuousClock.Instant.now.advanced(by: .seconds(-30))
    private var healthy = false
    private var needsSave = false

    init(hosts: URL, file: URL, refresh: @escaping () -> Void) {
        self.hosts = Hosts(url: hosts)
        self.file = file
        self.refresh = refresh
        if let data = try? Data(contentsOf: file),
           let state = try? JSONDecoder().decode(GuardUpdate.self, from: data) {
            rules = try? Enforcement(state)
        }
    }

    func reconcile(force: Bool = false) {
        guard rules != nil else { return }
        let changed = rules!.expire()
        needsSave = needsSave || changed
        let now = ContinuousClock.now
        guard force || changed || !healthy || lastCheck.duration(to: now) >= .seconds(10) else { return }
        lastCheck = now
        do {
            // Persist before opening. On expiry restore the block first.
            if rules!.state.policy.expires != 0 { try save() }
            if try hosts.apply(domains: rules!.blockedDomains) { refresh() }
            try save()
            healthy = true
        } catch {
            healthy = false
        }
    }

    private func save() throws {
        if needsSave, let rules {
            try JSONEncoder().encode(rules.state).write(to: file, options: .atomic)
            needsSave = false
        }
    }

    func exchange(_ data: Data?, agent: Bool, status: String, reply: (Data?, String) -> Void) {
        reconcile()
        if agent {
            lastSeen = .now
            if status != "balance" { agentStatus = ["idle", "denied", "pending", "ready", "error"].contains(status) ? status : "error" }
        } else if status == "authorize" {
            requestUntil = .now.advanced(by: .seconds(5))
        }
        if let data, !agent || status == "balance" {
            do {
                guard data.count < 2_000_000 else { throw Enforcement.Failure.invalid }
                let state = try JSONDecoder().decode(GuardUpdate.self, from: data)
                if agent {
                    guard let active = rules?.state, let id = active.walletID,
                          id == state.walletID, active.policy.sites == state.policy.sites,
                          active.policy.language == state.policy.language,
                          active.lockedUntil == state.lockedUntil, let date = state.serverTime,
                          date > (active.serverTime ?? .distantPast)
                    else { reply(nil, "stale"); return }
                }
                if rules == nil { rules = try Enforcement(state) }
                else { try rules!.replace(with: state) }
                needsSave = true
                reconcile(force: true)
            } catch Enforcement.Failure.locked {
                reply(nil, "locked")
                return
            } catch {
                reply(nil, "invalid")
                return
            }
        }
        let connected = lastSeen.map { $0.duration(to: .now) < .seconds(6) } ?? false
        var presented = rules?.state
        if !healthy, let snapshot = presented, snapshot.policy.expires > 0 {
            let p = snapshot.policy
            presented = GuardUpdate(policy: BrowserPolicy(sites: p.sites, until: nil, available: p.available,
                                                           language: p.language, bonusSeconds: p.bonusSeconds,
                                                           bonusPaused: p.canResumeBonus),
                                    lockedUntil: snapshot.lockedUntil, walletID: snapshot.walletID, serverTime: snapshot.serverTime)
        }
        let current = presented.flatMap { try? JSONEncoder().encode($0) }
        if agent, data == nil, requestUntil > .now {
            requestUntil = .now
            reply(current, "authorize")
            return
        }
        reply(current, !healthy ? "network" : (connected ? agentStatus : "noAgent"))
    }
}

private func refreshResolver() {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/dscacheutil")
    task.arguments = ["-flushcache"]
    try? task.run()
}

final class Endpoint: NSObject, NSXPCListenerDelegate, GuardIPC {
    let controller: GuardController
    let user: uid_t
    let team: String
    let agent: Bool

    init(_ controller: GuardController, owner: uid_t, team: String, agent: Bool) {
        self.controller = controller
        user = owner
        self.team = team
        self.agent = agent
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection link: NSXPCConnection) -> Bool {
        guard link.effectiveUserIdentifier == user else { return false }
        let bundle = agent ? GuardID.agent : GuardID.app
        link.setCodeSigningRequirement("anchor apple generic and identifier \"\(bundle)\" and certificate leaf[subject.OU] = \"\(team)\"")
        link.exportedInterface = NSXPCInterface(with: GuardIPC.self)
        link.exportedObject = self
        link.resume()
        return true
    }

    func exchange(_ update: Data?, status: String, reply: @escaping (Data?, String) -> Void) {
        controller.queue.async {
            self.controller.exchange(update, agent: self.agent, status: status, reply: reply)
        }
    }
}

#if !GUARD_TESTING
@main
struct GuardDaemon {
    static func main() throws {
        let args = CommandLine.arguments
        guard geteuid() == 0 else { exit(77) }
        umask(0o077)
        if args.count == 2, args[1] == "--remove-rules" {
            if try Hosts(url: URL(fileURLWithPath: "/private/etc/hosts")).apply(domains: []) {
                refreshResolver()
            }
            return
        }
        guard args.count == 3, let owner = uid_t(args[1]), owner > 0,
              args[2].range(of: "^[A-Z0-9]{10}$", options: .regularExpression) != nil else { exit(64) }
        let controller = GuardController(
            hosts: URL(fileURLWithPath: "/private/etc/hosts"),
            file: URL(fileURLWithPath: GuardID.directory + "/policy.json"),
            refresh: refreshResolver
        )
        let services = [false, true].map { agent -> (NSXPCListener, Endpoint) in
            let listener = NSXPCListener(machServiceName: agent ? GuardID.agent : GuardID.service)
            let endpoint = Endpoint(controller, owner: owner, team: args[2], agent: agent)
            listener.delegate = endpoint
            listener.resume()
            return (listener, endpoint)
        }
        let timer = DispatchSource.makeTimerSource(queue: controller.queue)
        timer.setEventHandler { controller.reconcile() }
        timer.schedule(deadline: .now(), repeating: .milliseconds(400), leeway: .milliseconds(50))
        timer.resume()
        withExtendedLifetime((timer, services)) { dispatchMain() }
    }
}
#endif
