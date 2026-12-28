import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings

enum TicketGroup {
    static let id = "group.com.igormirandasouza.doomticket"
    static let defaults = UserDefaults(suiteName: id)!
    static let expiry = DeviceActivityName("doom.expiry")
    static let openWallet = "doom.walletRequested"
    static let store = ManagedSettingsStore(named: .init("doom"))
    static let portuguese = "doom.isPortuguese"

    struct Profile: Equatable {
        let account: String
        var prefix: String { "doom.profile.\(account)." }
        var blocked: String { prefix + "blocked" }
        var tracked: String { prefix + "tracked" }
        var usagePrefix: String { prefix + "usage." }
        var totalsPrefix: String { prefix + "total." }
        func activity(_ taskID: String) -> DeviceActivityName { .init(usagePrefix + taskID) }
        func total(_ key: String) -> (day: String, taskID: String)? {
            guard key.hasPrefix(totalsPrefix) else { return nil }
            let fields = key.dropFirst(totalsPrefix.count).split(separator: ".", maxSplits: 1)
            guard fields.count == 2 else { return nil }
            return (String(fields[0]), String(fields[1]))
        }
    }

    static var profile: Profile? {
        get { defaults.string(forKey: "doom.account").map(Profile.init) }
        set { defaults.set(newValue?.account, forKey: "doom.account") }
    }

    static var blockedSelection: FamilyActivitySelection? {
        profile.flatMap { selection(key: $0.blocked) }
    }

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
        guard let selected = blockedSelection else { return }
        store.shield.applications = selected.applicationTokens.isEmpty ? nil : selected.applicationTokens
        store.shield.applicationCategories = selected.categoryTokens.isEmpty
            ? nil : .specific(selected.categoryTokens)
        store.shield.webDomains = selected.webDomainTokens.isEmpty ? nil : selected.webDomainTokens
    }

    static func record(seconds: Int, activity: DeviceActivityName, now: Date = Date()) {
        // Ignore callbacks from a monitor stopped during sign-out or task removal.
        guard let profile, activity.rawValue.hasPrefix(profile.usagePrefix) else { return }
        let taskID = String(activity.rawValue.dropFirst(profile.usagePrefix.count))
        guard defaults.stringArray(forKey: profile.tracked)?.contains(taskID) == true else { return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        // A delayed callback near midnight must not credit the previous day's
        // activity to a new day in which this much time hasn't yet elapsed.
        guard seconds > 0, seconds <= Int(now.timeIntervalSince(calendar.startOfDay(for: now))) else { return }
        let day = TicketClock.day(now, in: calendar.timeZone)
        let key = profile.totalsPrefix + day + "." + taskID
        if seconds > defaults.integer(forKey: key) { defaults.set(seconds, forKey: key) }
    }
}
