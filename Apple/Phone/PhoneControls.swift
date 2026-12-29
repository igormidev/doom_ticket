import ActivityKit
import Combine
import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

@MainActor
final class PhoneControls: ObservableObject {
    static let shared = PhoneControls()

    @Published private(set) var approved = false
    @Published var problem: String?
    private let center = DeviceActivityCenter()
    private let defaults = TicketGroup.defaults
    private var observation: AnyCancellable?
    private var expiration: Task<Void, Never>?
    private var activationFailure: String?
    private var usageTasks: Set<String>?
    private(set) var session = UUID()
    private(set) var draft: FamilyActivitySelection?
    private var currentIDs: [String] {
        get { TicketGroup.profile.flatMap { defaults.stringArray(forKey: $0.tracked) } ?? [] }
        set { if let profile = TicketGroup.profile { defaults.set(newValue, forKey: profile.tracked) } }
    }

    private init() {
        approved = Self.allowed(AuthorizationCenter.shared.authorizationStatus)
        observation = AuthorizationCenter.shared.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                let enabled = Self.allowed(status)
                guard self.approved != enabled else { return }
                self.approved = enabled
                if enabled {
                    self.problem = nil
                    self.refresh(deadline: TicketGroup.deadline)
                } else {
                    self.problem = L("Allow Screen Time access again in Settings → Screen Time.",
                                     "Permita o acesso novamente em Ajustes → Tempo de Uso.")
                }
            }
    }

    private static func allowed(_ status: AuthorizationStatus) -> Bool {
        if #available(iOS 26.4, *), status == .approvedWithDataAccess { return true }
        return status == .approved
    }

    func authorize() async {
        problem = nil
        if Self.allowed(AuthorizationCenter.shared.authorizationStatus) {
            approved = true
            refresh(deadline: TicketGroup.deadline)
            return
        }
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            approved = Self.allowed(AuthorizationCenter.shared.authorizationStatus)
            if approved {
                refresh(deadline: TicketGroup.deadline)
            } else {
                problem = Self.accessHelp
            }
        } catch FamilyControlsError.authorizationCanceled,
                FamilyControlsError.authenticationMethodUnavailable {
            problem = L(
                "Access is still off. Try again directly on your iPhone and confirm with Face ID or your passcode.",
                "O acesso continua desativado. Tente de novo no próprio iPhone e confirme com Face ID ou código.")
        } catch FamilyControlsError.networkError {
            problem = L("Check your internet connection and try again.",
                        "Confira a conexão com a internet e tente novamente.")
        } catch FamilyControlsError.authorizationConflict {
            problem = L("Check which apps already have access in Settings → Screen Time.",
                        "Veja quais apps já têm acesso em Ajustes → Tempo de Uso.")
        } catch {
            problem = Self.accessHelp
        }
    }

    private static var accessHelp: String {
        L("Check Doom Ticket access in Settings → Screen Time, then try again.",
          "Verifique o acesso do Doom Ticket em Ajustes → Tempo de Uso e tente de novo.")
    }

    func consumeOpenRequest() -> Bool {
        guard let date = defaults.object(forKey: TicketGroup.openWallet) as? Date else { return false }
        defaults.removeObject(forKey: TicketGroup.openWallet)
        return abs(date.timeIntervalSinceNow) < 120
    }

    private func validateUnlock() throws {
        guard TicketGroup.profile != nil else { throw CancellationError() }
        guard Self.allowed(AuthorizationCenter.shared.authorizationStatus) else {
            throw Problem(L("Allow Screen Time in Settings first.", "Permita o Tempo de Uso nos Ajustes."))
        }
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: TicketGroup.id) != nil else {
            throw Problem(L("Screen Time storage is unavailable.", "O armazenamento do Tempo de Uso está indisponível."))
        }
        guard let selection = TicketGroup.blockedSelection,
              !selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty || !selection.webDomainTokens.isEmpty else {
            throw Problem(L("Choose apps to block in Settings before using a ticket.",
                            "Escolha os apps para bloquear nos Ajustes antes de usar um bilhete."))
        }
    }

    private func installMonitor(until deadline: Date) throws {
        let dates = TicketClock.deadlineComponents(deadline)
        let schedule = DeviceActivitySchedule(intervalStart: dates.start, intervalEnd: dates.end, repeats: true)
        // Reuse the preflight schedule only when its wall-clock end precisely
        // matches the server deadline. A delayed response needs a new end.
        if center.schedule(for: TicketGroup.expiry) != schedule {
            try center.startMonitoring(TicketGroup.expiry, during: schedule)
        }
    }

    // Reserve the actual expiry monitor while shields are still in place.
    // Only refresh() may unlock after the server accepts the redemption.
    func prepareUnlock(seconds: Int) throws {
        try validateUnlock()
        guard seconds > 0, TicketGroup.deadline ?? .distantPast <= Date() else {
            throw Problem(L("Refresh your wallet before using this ticket.",
                            "Atualize a carteira antes de usar este bilhete."))
        }
        TicketGroup.lock()
        TicketGroup.deadline = nil
        try installMonitor(until: Date().addingTimeInterval(Double(seconds)))
    }

    private var shieldsCleared: Bool {
        let shield = TicketGroup.store.shield
        return shield.applications?.isEmpty != false && shield.applicationCategories == nil
            && shield.webDomains?.isEmpty != false
    }

    func confirmUnlock() throws {
        if let activationFailure { throw Problem(activationFailure) }
        try validateUnlock()
        guard let deadline = TicketGroup.deadline, deadline > Date(), expiration != nil,
              center.activities.contains(TicketGroup.expiry), shieldsCleared else {
            throw Problem(L("Unlock not confirmed. Refresh to retry the active ticket.",
                            "Liberação não confirmada. Atualize para tentar de novo com o bilhete ativo."))
        }
    }

    func refresh(deadline: Date?, timezone: String? = nil, account: String? = nil, tasks: [Goal]? = nil,
                 ticketSeconds: Int? = nil, isAmethyst: Bool = false) {
        if let account, TicketGroup.profile?.account != account {
            if TicketGroup.profile != nil { reset() }
            session = UUID()
            let profile = TicketGroup.Profile(account: account)
            TicketGroup.profile = profile
            // Keep the signed-out device shield until a verified account
            // takes over. A new account starts with its own empty selection.
            if defaults.data(forKey: profile.blocked) == nil {
                try? TicketGroup.save(FamilyActivitySelection(), key: profile.blocked)
            }
        }
        approved = Self.allowed(AuthorizationCenter.shared.authorizationStatus)
        defaults.set(portuguese, forKey: TicketGroup.portuguese)
        let changedZone = timezone != nil && TicketGroup.timeZone.identifier != timezone
        if let timezone { defaults.set(timezone, forKey: "doom.zone") }
        guard let profile = TicketGroup.profile else { return }
        if let tasks {
            if let id = PlaceSession.shared.taskID, !tasks.contains(where: { $0.id == id && $0.kind == "place" }) {
                PlaceSession.shared.reset()
            }
            let ids = Set(tasks.lazy.filter { $0.kind == "usage" }.map(\.id))
            if usageTasks != ids {
                usageTasks = ids
                reconcileUsage(ids, profile: profile)
            }
        }
        guard approved else { return }
        if let activationFailure, problem == activationFailure { problem = nil }
        activationFailure = nil
        let monitors = center.activities
        if let deadline, deadline > Date() {
            let changed = abs((TicketGroup.deadline ?? Date.distantPast).timeIntervalSince(deadline)) > 1
            if changed || !monitors.contains(TicketGroup.expiry) || expiration == nil || !shieldsCleared {
                do {
                    try arm(until: deadline, ticketSeconds: ticketSeconds, isAmethyst: isAmethyst)
                } catch {
                    // Never remove shields if iOS cannot arrange to restore them.
                    expiration?.cancel()
                    expiration = nil
                    TicketGroup.deadline = nil
                    TicketGroup.lock()
                    activationFailure = L("Unlock failed. Check Screen Time and refresh. ",
                                          "A liberação falhou. Confira o Tempo de Uso e atualize. ") + error.localizedDescription
                    problem = activationFailure
                }
            }
        } else {
            expiration?.cancel()
            expiration = nil
            TicketGroup.deadline = nil
            TicketGroup.lock()
            if monitors.contains(TicketGroup.expiry) { center.stopMonitoring([TicketGroup.expiry]) }
            finishTimers()
        }

        for id in currentIDs where changedZone || !monitors.contains(profile.activity(id)) {
            if let selection = TicketGroup.selection(key: profile.activity(id).rawValue) {
                do { try startUsage(id, selection, profile: profile) }
                catch { problem = error.localizedDescription }
            }
        }
    }

    private func reconcileUsage(_ ids: Set<String>, profile: TicketGroup.Profile) {
        // Detach deleted tasks before stopping their monitors. A delayed
        // threshold must not recreate an orphaned total in the app group.
        let tracked = currentIDs
        let remaining = tracked.filter { ids.contains($0) }
        if tracked != remaining { currentIDs = remaining }
        let obsolete = center.activities.filter {
            $0.rawValue.hasPrefix(profile.usagePrefix)
                && !ids.contains(String($0.rawValue.dropFirst(profile.usagePrefix.count)))
        }
        if !obsolete.isEmpty { center.stopMonitoring(obsolete) }
        for key in defaults.dictionaryRepresentation().keys {
            let taskID: String
            if key.hasPrefix(profile.usagePrefix) {
                taskID = String(key.dropFirst(profile.usagePrefix.count))
            } else if let total = profile.total(key) {
                taskID = total.taskID
            } else { continue }
            if !ids.contains(taskID) { defaults.removeObject(forKey: key) }
        }
    }

    private func arm(until deadline: Date, ticketSeconds: Int?, isAmethyst: Bool) throws {
        try validateUnlock()
        TicketGroup.deadline = deadline
        try installMonitor(until: deadline)
        guard deadline > Date() else {
            throw Problem(L("This ticket expired.", "Este bilhete expirou."))
        }
        TicketGroup.store.clearAllSettings()
        expiration?.cancel()
        expiration = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
            guard !Task.isCancelled, TicketGroup.deadline == deadline else { return }
            self?.refresh(deadline: nil)
        }

        let now = Date()
        let timers = Activity<TicketActivity>.activities
        finishTimers(except: deadline)
        guard ActivityAuthorizationInfo().areActivitiesEnabled, deadline > now,
              !timers.contains(where: { $0.content.state.deadline == deadline }) else { return }
        do {
            let attributes = TicketActivity(start: now, isPortuguese: portuguese, ticketSeconds: ticketSeconds, isAmethyst: isAmethyst)
            let content = ActivityContent(state: TicketActivity.ContentState(deadline: deadline), staleDate: deadline)
            _ = try Activity<TicketActivity>.request(attributes: attributes, content: content)
        } catch {
            problem = L("Ticket active. Live Activity is unavailable.", "Ticket ativo. A Atividade ao Vivo está indisponível.")
        }
    }

    private func finishTimers(except deadline: Date? = nil) {
        for timer in Activity<TicketActivity>.activities where timer.content.state.deadline != deadline {
            Task { await timer.end(nil, dismissalPolicy: .immediate) }
        }
    }

    func setBlocked(_ selected: FamilyActivitySelection) throws {
        guard let profile = TicketGroup.profile else { throw CancellationError() }
        try TicketGroup.save(selected, key: profile.blocked)
        if TicketGroup.deadline ?? .distantPast <= Date() { TicketGroup.lock() }
    }

    // Keep opaque Screen Time tokens on this device. Server and Mac only need
    // labels to convey that the phone contributes to the same goal.
    func stageUsage(_ selection: FamilyActivitySelection?) { draft = selection }

    func finalizeUsage(taskID: String) throws {
        guard let draft else { return }
        try setUsage(taskID: taskID, selection: draft)
        self.draft = nil
    }

    func setUsage(taskID: String, selection: FamilyActivitySelection) throws {
        guard let profile = TicketGroup.profile, usageTasks?.contains(taskID) == true else {
            throw CancellationError()
        }
        let name = profile.activity(taskID)
        if selection.applicationTokens.isEmpty {
            currentIDs.removeAll { $0 == taskID }
            center.stopMonitoring([name])
            defaults.removeObject(forKey: name.rawValue)
        } else {
            let previous = currentIDs
            let new = !previous.contains(taskID)
            guard !new || previous.count < 19 else {
                throw Problem(L("iOS can track up to 19 usage goals here. Remove an app group first.",
                                "O iOS pode monitorar até 19 metas de uso aqui. Remova um grupo primeiro."))
            }
            // includesPastActivity can deliver a threshold as soon as monitoring starts.
            if new { currentIDs = previous + [taskID] }
            do {
                try startUsage(taskID, selection, profile: profile)
                try TicketGroup.save(selection, key: name.rawValue)
            } catch {
                if new {
                    currentIDs = previous
                    center.stopMonitoring([name])
                }
                throw error
            }
        }
    }

    private func startUsage(_ taskID: String, _ selection: FamilyActivitySelection, profile: TicketGroup.Profile) throws {
        // An empty event means *all* apps, so never install one.
        guard !selection.applicationTokens.isEmpty else { return }
        let zone = TicketGroup.timeZone
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(timeZone: zone, hour: 0, minute: 0),
            intervalEnd: DateComponents(timeZone: zone, hour: 23, minute: 59, second: 59), repeats: true)
        // Keep the extension's event payload bounded, especially for larger
        // selections. Long sessions are credited in progressively larger steps.
        let minutes = Array(1...120) + Array(stride(from: 125, through: 480, by: 5))
            + Array(stride(from: 495, through: 1500, by: 15))
        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        for minute in minutes {
            events[DeviceActivityEvent.Name(String(minute))] = DeviceActivityEvent(
                applications: selection.applicationTokens,
                threshold: DateComponents(hour: minute / 60, minute: minute % 60),
                includesPastActivity: true)
        }
        try center.startMonitoring(profile.activity(taskID), during: schedule, events: events)
    }

    func usage() -> [(taskId: String, day: String, seconds: Int)] {
        guard let profile = TicketGroup.profile else { return [] }
        let days = TicketClock.recentDays(at: Date(), in: TicketGroup.timeZone)
        var totals: [(String, String, Int)] = []
        for key in defaults.dictionaryRepresentation().keys {
            guard let (day, id) = profile.total(key) else { continue }
            guard days.contains(day), usageTasks?.contains(id) != false else {
                defaults.removeObject(forKey: key); continue
            }
            let seconds = defaults.integer(forKey: key)
            if seconds > 0 { totals.append((id, day, seconds)) }
        }
        return totals.sorted { $0.1 < $1.1 }
    }

    func reset(delete: Bool = false) {
        session = UUID()
        expiration?.cancel()
        expiration = nil
        draft = nil
        usageTasks = nil
        problem = nil
        activationFailure = nil
        let profile = TicketGroup.profile
        TicketGroup.deadline = nil
        // Reapply device restrictions before detaching the profile. Ordinary
        // sign-out must not turn an active ticket into unlimited access.
        if delete { TicketGroup.store.clearAllSettings() } else { TicketGroup.lock() }
        TicketGroup.profile = nil
        finishTimers()
        center.stopMonitoring()
        if delete, let profile {
            for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(profile.prefix) {
                defaults.removeObject(forKey: key)
            }
        }
        defaults.removeObject(forKey: TicketGroup.openWallet)
        defaults.removeObject(forKey: "doom.zone")
        UserDefaults.standard.removeObject(forKey: "guideComplete")
        PlaceSession.shared.reset()
    }
}
