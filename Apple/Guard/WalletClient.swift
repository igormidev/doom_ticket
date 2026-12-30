import Foundation

/// Only the ledger fields used by the Mac wallet are decoded. The page never
/// selects an endpoint, account, ticket identifier or unlock deadline.
struct WalletLedger: Decodable {
    let now: Date
    let tickets: [Ticket]

    var active: Ticket? {
        tickets.first { $0.usedOn == "mac" && ($0.expiresAt ?? .distantPast) > now }
    }

    var available: [Ticket] {
        tickets.filter { $0.usedAt == nil && ($0.validUntil ?? .distantFuture) > now }
    }

    // The browser groups equal values. Spend the one expiring soonest,
    // keeping the longer-lived balance available on the user's devices.
    func ticket(for choice: WalletChoice) -> Ticket? {
        available.filter {
            ($0.isAmethyst == true) == choice.bonus && $0.seconds == choice.seconds
        }.min { ($0.validUntil ?? .distantFuture) < ($1.validUntil ?? .distantFuture) }
    }

    func update(for rules: GuardUpdate, received: Date = Date()) -> GuardUpdate {
        let items = available
        let bonus = items.first { $0.isAmethyst == true }
        let until = active?.expiresAt.map { received.addingTimeInterval($0.timeIntervalSince(now)) }
        let wallet = BrowserPolicy(sites: rules.policy.sites, until: until,
                                   available: items.filter { $0.isAmethyst != true }.map(\.seconds),
                                   language: rules.policy.language,
                                   bonusSeconds: bonus?.seconds, bonusPaused: bonus?.canResume == true)
        return GuardUpdate(policy: wallet, lockedUntil: rules.lockedUntil, walletID: rules.walletID, serverTime: now)
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum WalletClient {
    private static let transport: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 7
        return URLSession(configuration: config, delegate: NoRedirects(), delegateQueue: nil)
    }()

    static func read(_ session: WalletSession) async throws -> WalletLedger {
        do {
            return try await API.post("wallet", token: session.token, timeout: 6, session: transport)
        } catch let error as ServerError where error.error == "not_found" {
            return try await API.post("state", token: session.token, timeout: 6, session: transport)
        }
    }

    static func use(_ selection: WalletChoice, site: String, in ledger: WalletLedger,
                    session: WalletSession) async throws -> WalletLedger {
        guard ledger.active == nil else { throw ServerError(error: "active_ticket") }
        guard let ticket = ledger.ticket(for: selection) else { throw ServerError(error: "stale") }
        var fields: [String: Any] = ["ticketId": ticket.id, "target": site, "requestId": UUID().uuidString]
        if selection.bonus {
            guard ticket.seconds >= 60 || ticket.canResume else { throw ServerError(error: "bonus_minimum") }
            fields["expectedSeconds"] = ticket.seconds
        }
        let paid: WalletLedger
        do {
            paid = try await API.post("use", fields, token: session.token, timeout: 6, session: transport)
        } catch let error as URLError where [.timedOut, .networkConnectionLost].contains(error.code) {
            paid = try await API.post("use", fields, token: session.token, timeout: 6, session: transport)
        }
        guard paid.active?.id == ticket.id else { throw ServerError(error: "stale") }
        return paid
    }
}

/// Only a visible wallet polls. A click reads the ledger again and waits for
/// the daemon to apply the exact lease confirmed by Serverpod.
@MainActor
final class WalletCoordinator {
    typealias Publish = (GuardUpdate) async -> (GuardUpdate?, String)
    private let publish: Publish
    private let server: WalletServer
    private var session: WalletSession?
    private var state: GuardUpdate?
    private var lastRead: ContinuousClock.Instant?
    private var refreshing = false
    private var spending = false
    var revoked: (() -> Void)?

    init(server: WalletServer, publish: @escaping Publish) {
        self.server = server
        self.publish = publish
        server.refresh = { [weak self] in self?.refresh() }
        server.redeem = { [weak self] site, choice in
            guard let self else { return "unavailable" }
            return await self.redeem(site, choice)
        }
    }

    func configure(_ session: WalletSession?) {
        guard self.session != session else { return }
        self.session = session
        lastRead = nil
        if let state { show(state) }
    }

    func show(_ update: GuardUpdate) {
        let changed = state != nil && state?.walletID != update.walletID
        state = update
        let signedIn = session != nil && session?.id == update.walletID
        server.update(update.policy, reset: changed, error: signedIn ? nil : "unauthorized")
    }

    private func refresh() {
        guard !refreshing, !spending, let session, session.id == state?.walletID,
              state?.policy.expires == 0,
              lastRead.map({ $0.duration(to: .now) > .seconds(30) }) ?? true else { return }
        refreshing = true
        lastRead = .now
        Task {
            defer { refreshing = false }
            do {
                let ledger = try await WalletClient.read(session)
                guard !spending, session == self.session, let state, session.id == state.walletID else { return }
                let update = ledger.update(for: state)
                if state.policy != update.policy { _ = await publish(update) }
            } catch { _ = handle(error, for: session) }
        }
    }

    private func handle(_ error: Error, for session: WalletSession) -> String {
        guard session == self.session else { return "unauthorized" }
        guard let code = (error as? ServerError)?.error else { return "network" }
        switch code {
        case "unauthorized":
            configure(nil)
            revoked?()
            return code
        case "active_ticket", "bonus_minimum", "expired_ticket": return code
        default: return "stale"
        }
    }

    private func redeem(_ site: String, _ choice: WalletChoice) async -> String? {
        guard !spending else { return "busy" }
        guard let session, let initial = state, initial.walletID == session.id,
              initial.policy.sites.contains(site) else { return "unauthorized" }
        spending = true
        defer { spending = false; lastRead = nil }
        do {
            let ledger = try await WalletClient.read(session)
            guard self.session == session, let current = state, current.walletID == session.id,
                  current.policy.sites.contains(site) else { return "stale" }
            let fresh = ledger.update(for: current)
            guard fresh.policy == initial.policy, current.policy == initial.policy else {
                _ = await publish(fresh)
                return ledger.active == nil ? "stale" : "active_ticket"
            }
            let paid = try await WalletClient.use(choice, site: site, in: ledger, session: session)
            guard session == self.session, let latest = state, latest.walletID == session.id else { return "stale" }
            let (applied, result) = await publish(paid.update(for: latest))
            guard result != "network", let applied, applied.walletID == session.id,
                  applied.policy.expires > Int64(Date().timeIntervalSince1970 * 1000) else { return "network" }
            show(applied)
            return nil
        } catch { return handle(error, for: session) }
    }
}
