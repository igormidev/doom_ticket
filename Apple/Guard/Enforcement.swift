import Foundation

/// Access is a short lease. A positive balance (including bonus time) by
/// itself is never a lease. The daemon never receives bearer tokens or ticket IDs.
struct Enforcement {
    private(set) var state: GuardUpdate
    private var deadline: ContinuousClock.Instant?
    private var lock: ContinuousClock.Instant?
    private(set) var domains: [String]
    enum Failure: Error { case invalid, locked }

    init(_ initial: GuardUpdate, date: Date = Date(), clock: ContinuousClock.Instant = .now) throws {
        let policy = initial.policy
        guard policy.sites.count <= 1000, policy.sites.allSatisfy({ FocusPolicy.siteToAdd($0) == $0 }),
              policy.expires >= 0, policy.available.allSatisfy(BrowserPolicy.durations.contains),
              (0...BrowserPolicy.durations.upperBound).contains(policy.bonusSeconds ?? 0),
              ["en","pt"].contains(policy.language) else { throw Failure.invalid }
        state = initial
        domains = FocusPolicy.networkDomains(policy.sites)
        let remaining = Double(policy.expires) / 1000 - date.timeIntervalSince1970
        // All Mac passes, including long cumulative bonus tickets, are
        // issued only after Serverpod confirms redemption.
        if remaining > 0 { deadline = clock.advanced(by: .seconds(min(remaining, 31_536_000))) }
        if let until = initial.lockedUntil, until > date {
            lock = clock.advanced(by: .seconds(min(86400, until.timeIntervalSince(date))))
        }
    }

    mutating func replace(with update: GuardUpdate, date: Date = Date(), clock: ContinuousClock.Instant = .now) throws {
        var next = try Enforcement(update, date: date, clock: clock)
        if let lock, lock > clock {
            guard state.policy.sites == update.policy.sites else { throw Failure.locked }
            next.lock = lock
            next.state.lockedUntil = state.lockedUntil
        }
        // A stale foreground app may republish its settings after a browser
        // redemption. Accept its site edits, but never roll back the ledger.
        if let id = state.walletID, id == update.walletID, let current = state.serverTime,
           (update.serverTime ?? .distantPast) <= current {
            let p = state.policy
            next.state = GuardUpdate(policy: BrowserPolicy(sites: update.policy.sites,
                until: p.expires > 0 ? Date(timeIntervalSince1970: Double(p.expires) / 1000) : nil,
                available: p.available, language: update.policy.language,
                bonusSeconds: p.bonusSeconds, bonusPaused: p.canResumeBonus),
                lockedUntil: next.state.lockedUntil, walletID: id, serverTime: current)
            next.deadline = deadline
        }
        if state.policy.expires == next.state.policy.expires {
            next.deadline = deadline
        }
        self = next
    }

    /// Once expired, persist zero to avoid reopening an old pass if the
    /// wall clock moves backwards or the service restarts.
    @discardableResult
    mutating func expire(date: Date = Date(), clock: ContinuousClock.Instant = .now) -> Bool {
        let p = state.policy
        let ended = p.expires > 0 && ((deadline ?? clock) <= clock ||
            Double(p.expires) / 1000 <= date.timeIntervalSince1970)
        let lockEnded = state.lockedUntil != nil && (lock ?? clock) <= clock
        if ended { deadline = nil }
        if lockEnded { lock = nil }
        guard ended || lockEnded else { return false }
        let closed = BrowserPolicy(sites: p.sites, until: nil, available: p.available,
                                   language: p.language, bonusSeconds: p.bonusSeconds, bonusPaused: p.canResumeBonus)
        state = GuardUpdate(policy: ended ? closed : p, lockedUntil: lockEnded ? nil : state.lockedUntil,
                            walletID: state.walletID, serverTime: state.serverTime)
        return true
    }

    var blockedDomains: [String] { deadline == nil ? domains : [] }
}
