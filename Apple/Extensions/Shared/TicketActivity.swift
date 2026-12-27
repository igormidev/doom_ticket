import ActivityKit
import Foundation

struct TicketActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let deadline: Date
    }
    let start: Date
    let isPortuguese: Bool
}

enum TicketClock {
    static func deadlineComponents(_ deadline: Date) -> (start: DateComponents, end: DateComponents) {
        // The monitor starts at expiration. A short ticket therefore still uses a
        // valid schedule (minimum 15 minutes) without any "usage time" threshold.
        let start = Date(timeIntervalSince1970: deadline.timeIntervalSince1970.rounded(.up))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let units: Set<Calendar.Component> = [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second]
        return (utc.dateComponents(units, from: start),
                utc.dateComponents(units, from: start.addingTimeInterval(30 * 60)))
    }

    static func day(_ date: Date, in timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let date = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", date.year!, date.month!, date.day!)
    }

    static func recentDays(at now: Date, in timeZone: TimeZone) -> [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let yesterday = calendar.startOfDay(for: now).addingTimeInterval(-1)
        return [day(yesterday, in: timeZone), day(now, in: timeZone)]
    }
}
