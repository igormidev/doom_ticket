import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

enum TicketGroup {
    static let id = "group.com.igormirandasouza.doomticket"
    static let defaults = UserDefaults(suiteName: id)!
    static let expiry = DeviceActivityName("doom.expiry")
    static let usagePrefix = "doom.usage."
    static let blocked = "doom.blocked"
    static let openWallet = "doom.walletRequested"
    static let store = ManagedSettingsStore(named: .init("doom"))
    static let portuguese = "doom.isPortuguese"

    static var timeZone: TimeZone {
        let name = defaults.string(forKey: "doom.zone") ?? ""
        return TimeZone(identifier: name) ?? .current
    }

    static var deadline: Date? {
        get { defaults.object(forKey: "doom.deadline") as? Date }
        set { defaults.set(newValue, forKey: "doom.deadline") }
    }

    static func selection(key: String) -> FamilyActivitySelection? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? PropertyListDecoder().decode(FamilyActivitySelection.self, from: data)
    }

    static func save(_ selection: FamilyActivitySelection, key: String) throws {
        let data = try PropertyListEncoder().encode(selection)
        defaults.set(data, forKey: key)
    }

    static func lock() {
        // Never clear an existing shield if the app group is unavailable.
        guard let selected = selection(key: blocked) else { return }
        store.shield.applications = selected.applicationTokens.isEmpty ? nil : selected.applicationTokens
        store.shield.applicationCategories = selected.categoryTokens.isEmpty
            ? nil : .specific(selected.categoryTokens)
        store.shield.webDomains = selected.webDomainTokens.isEmpty ? nil : selected.webDomainTokens
    }

    static func usageKey(_ taskID: String, day: String) -> String {
        "doom.total.\(day).\(taskID)"
    }

    static func record(seconds: Int, taskID: String, now: Date = Date()) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        // A delayed callback near midnight must not credit the previous day's
        // activity to a new day in which this much time hasn't yet elapsed.
        guard seconds > 0, seconds <= Int(now.timeIntervalSince(calendar.startOfDay(for: now))) else { return }
        let key = usageKey(taskID, day: TicketClock.day(now, in: calendar.timeZone))
        if seconds > defaults.integer(forKey: key) { defaults.set(seconds, forKey: key) }
    }
}
