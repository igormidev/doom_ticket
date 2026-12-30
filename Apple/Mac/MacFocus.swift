import AppKit
import ApplicationServices
import Combine
import Foundation

/// Only the current process's non-prompting AX check authorizes a browser read.
/// The workspace, guide and background monitor share this check.
@MainActor
final class MacFocus: NSObject, ObservableObject {
    static let shared = MacFocus(preferences: .standard, guardEnabled: Bundle.main.bundleIdentifier == GuardID.app)
    private let preferences: UserDefaults
    private let readAccessibility: () -> Bool

    @Published private(set) var authorized: Bool
    @Published private(set) var sites: [String]
    @Published private(set) var blockedApps: [String]
    @Published private(set) var guardStatus = "offline"
    @Published private(set) var ruleLock: FocusCountdown?

    private var wallet: ((String) -> Void)?
    private var timer: Timer?
    private let channel: GuardChannel?
    private var calendar = Calendar(identifier: .gregorian)
    private var account: String?
    private var ledger = FocusLedger()
    private var dirty = false
    private var lastSave: Date = .distantPast
    private var usageApps: [String: [String]] = [:]
    private var activeUntil: Date?
    private var accessClock: FocusCountdown?
    private var ticketID: String?
    private var availableSeconds: [Int] = []
    private var bonusSeconds: Int?
    private var bonusPaused = false
    private var reading = false
    private var paused = false
    private var lastSample: (date: Date, bundle: String, site: String?)?
    private var lastPolicy: GuardUpdate?
    private let fallbackMenu = MenuCountdown()
    private var serverTime: Date?
    private var walletSession: WalletSession?
    private var lastWalletCheck = Date.distantPast
    var refreshWallet: (() -> Void)?
    @Published private(set) var paired = false
    private var lastPermissionCheck = Date.distantPast

    init(preferences: UserDefaults, guardEnabled: Bool = false,
         readAccessibility: @escaping () -> Bool = { AXIsProcessTrusted() }) {
        self.preferences = preferences
        self.readAccessibility = readAccessibility
        authorized = readAccessibility()
        channel = guardEnabled ? GuardChannel(agent: false) : nil
        sites = (preferences.stringArray(forKey: "focus.sites") ?? []).compactMap(FocusPolicy.siteToAdd)
        blockedApps = preferences.stringArray(forKey: "focus.apps") ?? []
        ruleLock = FocusCountdown(until: preferences.object(forKey: "focus.lock") as? Date, maximum: 86_400)
        super.init()
    }

    func start(onBlocked: @escaping (String) -> Void) {
        wallet = onBlocked
        checkPermission()
        guard timer == nil else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                      NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(pause), name: event, object: nil)
        }
        for event in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                      NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(resume), name: event, object: nil)
        }
        workspace.addObserver(self, selector: #selector(poll), name: NSWorkspace.didActivateApplicationNotification,
                              object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(save),
                                                name: NSApplication.willTerminateNotification, object: nil)
        let timer = Timer(timeInterval: 0.7, target: self, selector: #selector(poll), userInfo: nil, repeats: true)
        timer.tolerance = 0.08
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        poll()
    }

    func configure(usageApps: [String: [String]], activeUntil: Date?, ticketID: String?,
                   account: String, timeZone: String = TimeZone.current.identifier, availableSeconds: [Int] = [],
                   activeSeconds: Int = 1800, bonusSeconds: Int? = nil, bonusPaused: Bool = false,
                   session: String? = nil, serverTime: Date? = nil) {
        self.serverTime = serverTime
        if channel != nil, let session, walletSession?.token != session || !paired {
            let id = preferences.string(forKey: "focus.walletID").flatMap(UUID.init(uuidString:)) ?? UUID()
            preferences.set(id.uuidString, forKey: "focus.walletID")
            let pair = WalletSession(id: id, token: session)
            walletSession = pair
            WalletSession.send(pair) { [weak self] success in
                if self?.walletSession == pair { self?.paired = success }
            }
        }
        let changedAccount = account != self.account
        if changedAccount {
            save()
            self.account = account
            lastSample = nil
            ledger = preferences.data(forKey: ledgerKey).flatMap {
                try? JSONDecoder().decode(FocusLedger.self, from: $0)
            } ?? FocusLedger()
        }
        let reconcileUsage = changedAccount || self.usageApps != usageApps
        if self.ticketID != ticketID || reconcileUsage { lastSample = nil }
        self.usageApps = usageApps
        // Avoid rewriting the Guard's policy on every sync
        // solely because server round-trip times differ by milliseconds.
        let stable = self.ticketID == ticketID && self.activeUntil != nil && activeUntil != nil &&
            abs((self.activeUntil ?? .distantPast).timeIntervalSince(activeUntil ?? .distantPast)) < 0.5
        if !stable {
            self.activeUntil = activeUntil
            accessClock = FocusCountdown(until: activeUntil, maximum: TimeInterval(activeSeconds))
        }
        self.ticketID = ticketID
        self.availableSeconds = availableSeconds
        self.bonusSeconds = bonusSeconds
        self.bonusPaused = bonusPaused
        calendar.timeZone = TimeZone(identifier: timeZone) ?? .current
        if reconcileUsage && ledger.retainUsage(for: Set(usageApps.keys)) {
            dirty = true
            save()
        }
        publishPolicy()
    }

    /// Keep cumulative counters scoped to their account across sign-outs.
    /// Serverpod credits only increases over the last acknowledged total.
    func reset(delete: Bool = false) {
        if delete {
            if account != nil { preferences.removeObject(forKey: ledgerKey) }
        } else {
            save()
        }
        if channel != nil {
            preferences.removeObject(forKey: "focus.walletID")
            WalletSession.send(nil) { _ in }
        }
        walletSession = nil
        serverTime = nil
        paired = false
        refreshWallet = nil
        account = nil
        lastSample = nil
        dirty = false
        ledger = FocusLedger()
        usageApps = [:]
        ticketID = nil
        activeUntil = nil
        accessClock = nil
        fallbackMenu.update(0)
        availableSeconds = []
        bonusSeconds = nil
        bonusPaused = false
        publishPolicy()
    }

    func usage() -> [FocusLedger.Usage] { ledger.usage(now: Date(), calendar: calendar) }
    func activity() -> [FocusLedger.Activity] { ledger.activity() }

    func markUsage(taskId: String, day: String, seconds: Int) {
        ledger.acknowledge(taskId: taskId, day: day, seconds: seconds)
        dirty = true
        save()
    }

    func markActivity(ticketId: String, targets: [String: Int]) {
        ledger.acknowledge(ticketId: ticketId, targets: targets)
        dirty = true
        save()
    }

    // Revalidate at the point of use, even when the last poll was recent.
    // No call to AXIsProcessTrustedWithOptions with the prompt flag.
    @discardableResult
    func checkPermission() -> Bool {
        let permission = readAccessibility()
        lastPermissionCheck = Date()
        if authorized != permission {
            authorized = permission
            lastSample = nil
            if !authorized { save() }
        }
        return permission
    }

    func ifAccessMissing(_ action: () -> Void) {
        guard !checkPermission() else { return }
        action()
    }

    func lockRules() {
        guard ruleLock == nil, !sites.isEmpty || !blockedApps.isEmpty else { return }
        let end = Date().addingTimeInterval(86_400)
        preferences.set(end, forKey: "focus.lock")
        ruleLock = FocusCountdown(until: end, maximum: 86_400)
        publishPolicy()
    }

    private func reconcileClocks(now: Date) {
        if let ruleLock {
            let remaining = ruleLock.remaining()
            let saved = preferences.object(forKey: "focus.lock") as? Date
            if remaining <= 0 {
                self.ruleLock = nil
                preferences.removeObject(forKey: "focus.lock")
            } else if abs((saved ?? .distantPast).timeIntervalSince(now) - remaining) > 2 {
                preferences.set(now.addingTimeInterval(remaining), forKey: "focus.lock")
            }
        }
        guard let accessClock else { return }
        let remaining = accessClock.remaining()
        if remaining <= 0 {
            self.accessClock = nil
            publishPolicy()
        } else if abs((activeUntil ?? .distantPast).timeIntervalSince(now) - remaining) > 2 {
            activeUntil = now.addingTimeInterval(remaining)
            lastSample = nil
            publishPolicy()
        }
    }

    func changeApps(_ selection: [String]) {
        guard ruleLock == nil else { return }
        blockedApps = Array(Set(selection.filter {
            FocusPolicy.canSelect($0, ownID: Bundle.main.bundleIdentifier)
        })).sorted()
        preferences.set(blockedApps, forKey: "focus.apps")
    }

    func changeSites(_ selection: [String]) {
        guard ruleLock == nil else { return }
        sites = Array(Set(selection.compactMap(FocusPolicy.siteToAdd))).sorted()
        preferences.set(sites, forKey: "focus.sites")
        lastSample = nil
        publishPolicy()
    }

    private var unlocked: Bool { (accessClock?.remaining() ?? 0) > 0 && ticketID != nil }
    private var ledgerKey: String { "focus.ledger." + (account ?? "") }

    @objc private func save() {
        guard dirty, account != nil else { return }
        ledger.prune(now: Date(), calendar: calendar, active: ticketID)
        guard let data = try? JSONEncoder().encode(ledger) else { return }
        preferences.set(data, forKey: ledgerKey)
        dirty = false
        lastSave = Date()
    }

    @objc private func pause() {
        paused = true
        lastSample = nil
        save()
    }

    @objc private func resume() {
        paused = false
        lastSample = nil
        checkPermission()
        poll()
    }

    @objc private func poll() {
        let now = Date()
        reconcileClocks(now: now)
        // The agent normally owns the menu item, even with no window open.
        // A standalone or network-only installation can still show it while running.
        if unlocked, let activeUntil, ["offline", "noAgent", "network"].contains(guardStatus) {
            fallbackMenu.update(Int64(activeUntil.timeIntervalSince1970 * 1_000))
        } else {
            fallbackMenu.update(0)
        }
        if paired, now.timeIntervalSince(lastWalletCheck) > 3 {
            lastWalletCheck = now
            checkGuard()
        }
        if abs(now.timeIntervalSince(lastPermissionCheck)) >= 2 { checkPermission() }
        if abs(now.timeIntervalSince(lastSave)) > 5 { save() }
        guard authorized, !paused else { return }
        guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
              id != Bundle.main.bundleIdentifier, app.activationPolicy == .regular else {
            lastSample = nil
            return
        }
        if blockedApps.contains(id), !unlocked, FocusPolicy.canSelect(id, ownID: Bundle.main.bundleIdentifier) {
            lastSample = nil
            app.hide()
            openWallet(id)
            return
        }
        guard !sites.isEmpty, BrowserWindow.supported.contains(id) else {
            finishSample(bundle: id, window: nil)
            return
        }
        guard !reading else { return }
        reading = true
        let pid = app.processIdentifier
        Task { [weak self] in
            let window = await Task.detached(priority: .utility) { BrowserWindow.read(pid: pid) }.value
            guard let self else { return }
            reading = false
            guard !paused, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
                  checkPermission() else { return }
            finishSample(bundle: id, window: window)
        }
    }

    private func finishSample(bundle: String, window: BrowserWindow?) {
        // The Guard owns site navigation, even when this process is
        // terminated. AX only attributes time and never takes browser focus.
        guard window?.isTicketPage != true else { lastSample = nil; return }
        let now = Date()
        let site = FocusPolicy.match(window?.host, in: sites)
        let tasks = usageApps.compactMap { task, pool in pool.contains(bundle) ? task : nil }
        let target = site ?? (blockedApps.contains(bundle) ? bundle : nil)
        let blocked = !unlocked && (site != nil || blockedApps.contains(bundle))

        // Consecutive samples only. A tab switch never gives two sites credit
        // for the same interval, and a suspended process cannot earn time.
        if account != nil, let prior = lastSample, prior.bundle == bundle, Self.recentInput {
            let matchingTarget = prior.site == site ? target : nil
            if !tasks.isEmpty || (ticketID != nil && matchingTarget != nil) {
                ledger.record(from: prior.date, to: now, calendar: calendar,
                              tasks: blocked ? [] : tasks, ticket: ticketID,
                              expires: activeUntil, target: matchingTarget)
                dirty = true
            }
        }
        lastSample = blocked ? nil : (now, bundle, site)
    }

    private static var recentInput: Bool {
        let events: [CGEventType] = [.keyDown, .mouseMoved, .leftMouseDown, .rightMouseDown, .scrollWheel, .leftMouseDragged]
        return events.contains {
            CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) < 90
        }
    }

    private func openWallet(_ target: String) {
        wallet?(target)
        NSApp.unhide(nil)
        NSApp.activate()
        if let window = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        }
    }

    func publishPolicy() {
        guard let channel else { return }
        let policy = BrowserPolicy(sites: sites, until: unlocked ? activeUntil : nil,
                                   available: availableSeconds, language: L("en", "pt"),
                                   bonusSeconds: bonusSeconds, bonusPaused: bonusPaused)
        let update = GuardUpdate(policy: policy, lockedUntil: preferences.object(forKey: "focus.lock") as? Date,
                                 walletID: walletSession?.id, serverTime: serverTime)
        channel.exchange(lastPolicy == update ? nil : update) { [weak self] current, status in
            guard let self else { return }
            lastPolicy = current
            guardStatus = status
        }
    }

    func checkGuard(authorize: Bool = false) {
        channel?.exchange(nil, status: authorize ? "authorize" : "") { [weak self] current, status in
            guard let self else { return }
            guardStatus = status
            if let current, current.walletID == walletSession?.id, let stamp = current.serverTime,
               stamp > (serverTime ?? .distantPast) {
                // Another trusted process redeemed a ticket. Fetch the authoritative
                // ticket ID for usage attribution instead of republishing stale state.
                refreshWallet?()
                return
            }
            // If the service was installed or restarted after login, send
            // the last confirmed account state before declaring it ready.
            if status != "offline", current != lastPolicy || current == nil, account != nil {
                lastPolicy = nil
                publishPolicy()
            }
        }
    }
}
