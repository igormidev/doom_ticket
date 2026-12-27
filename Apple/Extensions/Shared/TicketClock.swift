import Foundation

enum TicketClock {
    static func deadlineComponents(_ deadline: Date) -> (start: DateComponents, end: DateComponents) {
        // The ongoing daily interval ends at expiry and the next begins one
        // second later. Either callback can re-lock, even if the phone was
        // asleep for the entire ticket. A 5-minute ticket still has a valid
        // monitor interval (at least 15 minutes). UTC avoids daylight jumps.
        let end = Date(timeIntervalSince1970: deadline.timeIntervalSince1970.rounded(.up))
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let units: Set<Calendar.Component> = [.calendar, .timeZone, .hour, .minute, .second]
        return (utc.dateComponents(units, from: end.addingTimeInterval(1)),
                utc.dateComponents(units, from: end))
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
