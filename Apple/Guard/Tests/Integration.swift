import Foundation

// The anonymous listener tests real XPC calls and the production controller
// with no launchd registration, system files or privileges.
private final class Peer: NSObject, NSXPCListenerDelegate {
    let listener = NSXPCListener.anonymous()
    let endpoint: Endpoint
    let channel: NSXPCConnection

    init(_ controller: GuardController, agent: Bool) {
        endpoint = Endpoint(controller, owner: getuid(), team: "TEST", agent: agent)
        channel = NSXPCConnection(listenerEndpoint: listener.endpoint)
        super.init()
        listener.delegate = self
        listener.resume()
        channel.remoteObjectInterface = NSXPCInterface(with: GuardIPC.self)
        channel.resume()
    }

    deinit {
        channel.invalidate()
        listener.invalidate()
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection link: NSXPCConnection) -> Bool {
        link.exportedInterface = NSXPCInterface(with: GuardIPC.self)
        link.exportedObject = endpoint
        link.resume()
        return true
    }

    func call(_ update: GuardUpdate? = nil, _ status: String = "ready") throws -> (GuardUpdate?, String) {
        var received: Data?
        var code = "missing"
        let service = channel.synchronousRemoteObjectProxyWithErrorHandler { _ in } as! GuardIPC
        service.exchange(try update.map { try JSONEncoder().encode($0) }, status: status) {
            received = $0
            code = $1
        }
        return (try received.map { try JSONDecoder().decode(GuardUpdate.self, from: $0) }, code)
    }
}

@main
struct Integration {
    static func main() throws {
        let fs = FileManager.default
        let folder = fs.temporaryDirectory.appending(path: UUID().uuidString)
        try fs.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fs.removeItem(at: folder) }
        let hosts = folder.appending(path: "hosts")
        let state = folder.appending(path: "policy.json")
        let base = "127.0.0.1 localhost\n"
        try Data(base.utf8).write(to: hosts)
        func contents() throws -> String { try String(contentsOf: hosts, encoding: .utf8) }
        func expect(_ result: Bool, line: UInt = #line) { precondition(result, "Guard integration line \(line)") }
        func fixture(_ until: Date? = nil, sites: [String] = ["youtube.com"]) -> GuardUpdate {
            GuardUpdate(policy: BrowserPolicy(sites: sites, until: until, available: [300], language: "pt"),
                        lockedUntil: nil)
        }
        var flushes = 0
        func daemon() -> GuardController { GuardController(hosts: hosts, file: state) { flushes += 1 } }
        do {
            let controller = daemon()
            let desktop = Peer(controller, agent: false)
            let tabs = Peer(controller, agent: true)
            let initial = fixture()
            try expect(desktop.call(initial).0 == initial)
            try expect(tabs.call().0 == initial)
            try expect(desktop.call().1 == "ready")
            try expect(contents().contains("www.youtube.com") && !contents().contains("music.youtube.com"))
            try expect(tabs.call(fixture(Date().addingTimeInterval(100))).0 == initial)
            try expect(desktop.call(fixture(nil, sites: ["bad\nline"])).1 == "invalid")
            try expect(desktop.call(nil, "authorize").1 == "ready")
            try expect(tabs.call().1 == "authorize")
            try expect(tabs.call().1 == "ready")
            expect(flushes == 1)
            let paid = fixture(Date().addingTimeInterval(2))
            try expect(desktop.call(paid).0 == paid)
            try expect(contents() == base && flushes == 2)
        }
        let relaunched = daemon()
        let agent = Peer(relaunched, agent: true)
        try expect((agent.call().0?.policy.expires ?? 0) > 0)
        Thread.sleep(forTimeInterval: 2.1)
        relaunched.queue.sync { relaunched.reconcile() }
        try expect(agent.call().0?.policy.expires == 0)
        try expect(contents().contains("www.youtube.com") && flushes == 3)
        let desktop = Peer(relaunched, agent: false)
        try expect(desktop.call(fixture(nil, sites: [])).0?.policy.sites == [])
        try expect(contents() == base && flushes == 4)
        // The signed agent may advance only the current user's ledger. It
        // must never be able to rewrite the desktop's protected settings.
        let id = UUID(), stamp = Date()
        let initial = GuardUpdate(policy: fixture().policy, lockedUntil: nil, walletID: id, serverTime: stamp)
        try expect(desktop.call(initial).0 == initial)
        let purchase = GuardUpdate(policy: fixture(stamp.addingTimeInterval(60)).policy,
                                   lockedUntil: nil, walletID: id, serverTime: stamp.addingTimeInterval(1))
        var other = purchase
        other.walletID = UUID()
        try expect(agent.call(other, "balance").1 == "stale")
        other = purchase
        other.lockedUntil = stamp.addingTimeInterval(100)
        try expect(agent.call(other, "balance").1 == "stale")
        let noSites = GuardUpdate(policy: fixture(nil, sites: []).policy, lockedUntil: nil,
                                  walletID: id, serverTime: purchase.serverTime)
        try expect(agent.call(noSites, "balance").1 == "stale")
        try expect(contents().contains("www.youtube.com"))
        try expect(agent.call(purchase, "balance").0 == purchase)
        try expect(agent.call(purchase, "balance").1 == "stale")
        try expect(desktop.call(initial).0 == purchase && contents() == base)
        // A successful pause must close the actual network lease. An older
        // update must not undo that or discard the new resumable balance.
        let paused = GuardUpdate(policy: BrowserPolicy(sites: ["youtube.com"], until: nil, available: [3240],
                                 language: "pt", bonusSeconds: 17, bonusPaused: true), lockedUntil: nil,
                                 walletID: id, serverTime: stamp.addingTimeInterval(2))
        try expect(desktop.call(paused).0 == paused && contents().contains("www.youtube.com"))
        try expect(agent.call(purchase, "balance").1 == "stale")
        try expect(desktop.call(purchase).0 == paused)
        try expect(agent.call().0?.policy.canResumeBonus == true)
        try expect(JSONDecoder().decode(GuardUpdate.self, from: Data(contentsOf: state)) == paused)
        // An unwritable lease file must not allow even a temporary unlock.
        _ = try desktop.call(fixture())
        try expect(agent.call(purchase, "balance").1 == "stale")
        try fs.removeItem(at: state)
        try fs.createDirectory(at: state, withIntermediateDirectories: false)
        let failed = try desktop.call(fixture(Date().addingTimeInterval(5)))
        try expect(failed.1 == "network" && failed.0?.policy.expires == 0 && contents().contains("www.youtube.com"))
        print("PASS XPC, scoped agent updates, stale reads, logout, expiry, restart, disk failure and cleanup")
    }
}
