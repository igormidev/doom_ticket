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
    private var draft: FamilyActivitySelection?
    private var currentIDs: [String] {
        get { defaults.stringArray(forKey: "doom.tracked") ?? [] }
        set { defaults.set(newValue, forKey: "doom.tracked") }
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
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            approved = Self.allowed(AuthorizationCenter.shared.authorizationStatus)
            if approved { refresh(deadline: TicketGroup.deadline) }
        } catch {
            problem = error.localizedDescription + "\n" + L(
                "Go to Settings → Screen Time and allow access for Doom Ticket.",
                "Em Ajustes → Tempo de Uso, permita o acesso para o Doom Ticket.")
        }
    }

    func consumeOpenRequest() -> Bool {
        guard let date = defaults.object(forKey: TicketGroup.openWallet) as? Date else { return false }
        defaults.removeObject(forKey: TicketGroup.openWallet)
        return abs(date.timeIntervalSinceNow) < 120
    }

    func refresh(deadline: Date?, timezone: String? = nil) {
        approved = Self.allowed(AuthorizationCenter.shared.authorizationStatus)
        defaults.set(portuguese, forKey: TicketGroup.portuguese)
        guard approved else { return }
        let changedZone = timezone != nil && TicketGroup.timeZone.identifier != timezone
        if let timezone { defaults.set(timezone, forKey: "doom.zone") }
        let monitors = center.activities
        if let deadline, deadline > Date() {
            if abs((TicketGroup.deadline ?? Date.distantPast).timeIntervalSince(deadline)) > 1 || !monitors.contains(TicketGroup.expiry) || expiration == nil {
                do {
                    try arm(until: deadline)
                } catch {
                    // Never remove shields if iOS cannot arrange to restore them.
                    TicketGroup.deadline = nil
                    TicketGroup.lock()
                    problem = L("Unlock failed. Check Screen Time and refresh. ",
                                "A liberação falhou. Confira o Tempo de Uso e atualize. ") + error.localizedDescription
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

        for id in currentIDs where changedZone || !monitors.contains(activity(id)) {
            if let selection = TicketGroup.selection(key: activity(id).rawValue) {
                do { try startUsage(id, selection) }
                catch { problem = error.localizedDescription }
            }
        }
    }

    private func arm(until deadline: Date) throws {
        let dates = TicketClock.deadlineComponents(deadline)
        let schedule = DeviceActivitySchedule(intervalStart: dates.start, intervalEnd: dates.end, repeats: false)
        try center.startMonitoring(TicketGroup.expiry, during: schedule)
        guard deadline > Date() else {
            TicketGroup.lock()
            return
        }
        TicketGroup.deadline = deadline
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
            let attributes = TicketActivity(start: now, isPortuguese: portuguese)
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
        try TicketGroup.save(selected, key: TicketGroup.blocked)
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
        let name = activity(taskID)
        if selection.applicationTokens.isEmpty {
            center.stopMonitoring([name])
            defaults.removeObject(forKey: name.rawValue)
            currentIDs.removeAll { $0 == taskID }
        } else {
            try startUsage(taskID, selection)
            try TicketGroup.save(selection, key: name.rawValue)
            if !currentIDs.contains(taskID) { currentIDs.append(taskID) }
        }
    }

    private func activity(_ taskID: String) -> DeviceActivityName {
        DeviceActivityName(TicketGroup.usagePrefix + taskID)
    }

    private func startUsage(_ taskID: String, _ selection: FamilyActivitySelection) throws {
        // An empty event means *all* apps, so never install one.
        guard !selection.applicationTokens.isEmpty else { return }
        guard currentIDs.contains(taskID) || currentIDs.count < 19 else {
            throw Problem(L("iOS can track up to 19 usage goals here. Remove an app group first.",
                            "O iOS pode monitorar até 19 metas de uso aqui. Remova um grupo primeiro."))
        }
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
        try center.startMonitoring(activity(taskID), during: schedule, events: events)
    }

    func usage() -> [(taskId: String, day: String, seconds: Int)] {
        let days = TicketClock.recentDays(at: Date(), in: TicketGroup.timeZone)
        var totals: [(String, String, Int)] = []
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("doom.total.") {
            let pieces = key.split(separator: ".", maxSplits: 3)
            guard pieces.count == 4 else { continue }
            let day = String(pieces[2])
            let id = String(pieces[3])
            guard days.contains(day) else { defaults.removeObject(forKey: key); continue }
            let seconds = defaults.integer(forKey: key)
            if seconds > 0 { totals.append((id, day, seconds)) }
        }
        return totals.sorted { $0.1 < $1.1 }
    }

    func reset() {
        expiration?.cancel()
        expiration = nil
        draft = nil
        finishTimers()
        center.stopMonitoring()
        TicketGroup.store.clearAllSettings()
        defaults.removePersistentDomain(forName: TicketGroup.id)
        PlaceSession.shared.reset()
    }
}
