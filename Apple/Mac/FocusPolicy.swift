import Foundation

enum FocusPolicy {
    /// An address bar may contain a full URL, a bare host, or unrelated search
    /// text. Keep only public, normalized hostnames. Never persist the address.
    static func host(_ input: String) -> String? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.contains("\\"), !text.isEmpty,
              let url = URL(string: text.contains("://") ? text : "https://" + text),
              ["https", "http"].contains(url.scheme?.lowercased()),
              url.user == nil, url.password == nil,
              var host = url.host?.lowercased() else { return nil }
        if host.hasSuffix(".") { host.removeLast() }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard host.count <= 253, labels.count > 1, let tld = labels.last,
              tld.count >= 2, !tld.allSatisfy(\.isNumber),
              !["localhost", "local"].contains(tld),
              labels.allSatisfy({ label in
                  (1...63).contains(label.count) && label.first != "-" && label.last != "-" &&
                  label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
              }) else { return nil }
        return host
    }

    static func siteToAdd(_ text: String) -> String? {
        guard let domain = host(text), !isMusic(domain) else { return nil }
        if domain.hasPrefix("www."), let base = host(String(domain.dropFirst(4))) { return base }
        return domain
    }

    static func isMusic(_ domain: String) -> Bool {
        domain == "music.youtube.com" || domain.hasSuffix(".music.youtube.com")
    }

    private static let youtubeAliases = ["youtu.be", "youtube-nocookie.com"]
    private static let youtube = "youtube.com"

    /// hosts accepts only exact names. Shared media, authentication
    /// and API hosts (including googlevideo.com) also serve YouTube Music.
    static func networkDomains(_ sites: [String]) -> [String] {
        var domains = Set<String>()
        for site in sites where siteToAdd(site) == site {
            for prefix in ["", "www.", "m.", "mobile."] {
                let name = prefix + site
                if host(name) == name && !isMusic(name) { domains.insert(name) }
            }
            if site == youtube {
                domains.formUnion(["gaming.youtube.com", "kids.youtube.com", "tv.youtube.com"])
                for alias in youtubeAliases { domains.formUnion([alias, "www." + alias]) }
            }
        }
        return domains.sorted()
    }

    /// Report only the configured entry, even if the actual subdomain is private.
    static func match(_ host: String?, in sites: [String]) -> String? {
        guard let host, !isMusic(host) else { return nil }
        if let match = sites.filter({ host == $0 || host.hasSuffix("." + $0) }).max(by: { $0.count < $1.count }) {
            return match
        }
        if sites.contains(youtube), youtubeAliases.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
            return youtube
        }
        return nil
    }

    static func canSelect(_ bundle: String, ownID: String?) -> Bool {
        guard !bundle.isEmpty, bundle.count <= 256, bundle != ownID else { return false }
        return ![
            "com.apple.finder", "com.apple.systempreferences", "com.apple.systemevents",
            "com.apple.dock", "com.apple.loginwindow", "com.apple.activitymonitor",
            "com.apple.systemuiserver", "com.apple.securityagent", "com.apple.controlcenter",
            "com.igormirandasouza.doomticket"
        ].contains(bundle.lowercased())
    }
}

/// The persisted date survives restarts, while an in-process countdown
/// keeps advancing through sleep and ignores changes to the wall clock.
struct FocusCountdown {
    private let deadline: ContinuousClock.Instant

    init?(until: Date?, maximum: TimeInterval, now: Date = Date(),
          clock: ContinuousClock.Instant = .now) {
        guard let until, until > now, maximum > 0 else { return nil }
        deadline = clock.advanced(by: .seconds(min(maximum, until.timeIntervalSince(now))))
    }

    func remaining(at clock: ContinuousClock.Instant = .now) -> TimeInterval {
        let parts = clock.duration(to: deadline).components
        return max(0, Double(parts.seconds) + Double(parts.attoseconds) / 1e18)
    }
}

/// Monotonic snapshots make repeated syncs harmless. Separate acknowledged
/// counts allow another sample to arrive while a request is in flight.
struct FocusLedger: Codable {
    typealias Usage = (taskId: String, day: String, seconds: Int)
    typealias Activity = (ticketId: String, targets: [String: Int])

    private struct Counter: Codable {
        var duration: TimeInterval = 0
        var acknowledged = 0
        var seconds: Int { Int(duration) }
    }

    private var days: [String: [String: Counter]] = [:]
    private var tickets: [String: [String: Counter]] = [:]

    static func day(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    private func relevantDays(now: Date, calendar: Calendar) -> [String] {
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        return [Self.day(yesterday, calendar: calendar), Self.day(now, calendar: calendar)]
    }

    mutating func record(from: Date, to: Date, calendar: Calendar, tasks: [String],
                         ticket: String?, expires: Date?, target: String?) {
        // Ignore clock jumps and gaps while suspended, asleep or on another desktop.
        guard to > from, to.timeIntervalSince(from) <= 3 else { return }
        if !tasks.isEmpty {
            var cursor = from
            while cursor < to, let day = calendar.dateInterval(of: .day, for: cursor) {
                let boundary = min(day.end, to)
                guard boundary > cursor else { break }
                let key = Self.day(cursor, calendar: calendar)
                for task in Set(tasks) {
                    days[key, default: [:]][task, default: Counter()].duration += boundary.timeIntervalSince(cursor)
                }
                cursor = boundary
            }
        }
        if let ticket, let expires, expires > from, let target,
           tickets[ticket]?[target] != nil || (tickets[ticket]?.count ?? 0) < 200 {
            let duration = min(expires, to).timeIntervalSince(from)
            tickets[ticket, default: [:]][target, default: Counter()].duration += duration
        }
    }

    func usage(now: Date, calendar: Calendar) -> [Usage] {
        relevantDays(now: now, calendar: calendar).flatMap { day -> [Usage] in
            (days[day] ?? [:]).compactMap { id, count in
                count.acknowledged < count.seconds ? (id, day, count.seconds) : nil
            }.sorted { $0.taskId < $1.taskId }
        }
    }

    func activity() -> [Activity] {
        tickets.compactMap { id, counts -> Activity? in
            guard counts.values.contains(where: { $0.acknowledged < $0.seconds }) else { return nil }
            return (id, counts.mapValues(\.seconds).filter { $0.value > 0 })
        }.sorted { $0.ticketId < $1.ticketId }
    }

    mutating func acknowledge(taskId: String, day: String, seconds: Int) {
        guard var value = days[day]?[taskId] else { return }
        value.acknowledged = max(value.acknowledged, min(seconds, value.seconds))
        days[day]?[taskId] = value
    }

    mutating func acknowledge(ticketId: String, targets: [String: Int]) {
        for (target, seconds) in targets {
            guard var value = tickets[ticketId]?[target] else { continue }
            value.acknowledged = max(value.acknowledged, min(seconds, value.seconds))
            tickets[ticketId]?[target] = value
        }
    }

    // Tasks own only their usage counters. An earned ticket still has its
    // own activity to upload after the originating task is removed.
    mutating func retainUsage(for taskIDs: Set<String>) -> Bool {
        var changed = false
        for (day, counters) in days {
            let kept = counters.filter { taskIDs.contains($0.key) }
            guard kept.count != counters.count else { continue }
            days[day] = kept.isEmpty ? nil : kept
            changed = true
        }
        return changed
    }

    mutating func prune(now: Date, calendar: Calendar, active: String?) {
        let keep = relevantDays(now: now, calendar: calendar)
        days = days.filter { keep.contains($0.key) }
        tickets = tickets.filter { id, counts in
            id == active || counts.values.contains { $0.seconds > $0.acknowledged }
        }
    }
}
