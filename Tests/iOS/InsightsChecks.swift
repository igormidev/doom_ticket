import Foundation

@main
struct InsightsChecks {
    static func main() {
        let formatter = ISO8601DateFormatter()
        let zone = TimeZone(identifier: "America/New_York")!
        precondition(TicketMetal.presets.map(\.seconds) == [180, 300, 600, 900, 1800])
        for (seconds, expected) in [
            (Int.min, TicketMetal.copper), (0, .copper), (239, .copper), (240, .bronze),
            (449, .bronze), (450, .silver), (749, .silver), (750, .gold),
            (1349, .gold), (1350, .diamond), (Int.max, .diamond)
        ] {
            precondition(TicketMetal.nearest(seconds) == expected)
        }
        precondition(!TicketMetal.presets.contains(.amethyst))
        precondition(IslandField.colorSteps == [240, 450, 750, 1350])
        let deadline = Date(timeIntervalSinceReferenceDate: 86400)
        for remaining in 0...7200 {
            let now = deadline.addingTimeInterval(-Double(remaining))
            let field = IslandField.fields.last { field in
                field.minimum == 0 || now < IslandField.boundary(field.minimum, ending: deadline)
            }!
            let clock = String(format: "%d:%02d", remaining / 60, remaining % 60)
            let label = field.minutes ? String(clock.prefix(field.digits)) + "m" : String(clock.suffix(field.digits))
            let expected = remaining >= 60 ? "\(remaining / 60)m" : "\(remaining)"
            precondition(label == expected, "\(clock) rendered as \(label)")
            let step = IslandField.colorSteps.last { now < IslandField.boundary($0, ending: deadline) }
            precondition(TicketMetal.nearest(step ?? 0) == TicketMetal.nearest(remaining))
        }
        precondition(isCancelledRequest(URLError(.cancelled)))
        precondition(isCancelledRequest(CancellationError()))
        precondition(isCancelledRequest(CocoaError(.userCancelled)))
        precondition(!isCancelledRequest(URLError(.timedOut)))
        precondition(!isCancelledRequest(ServerError(error: "bonus_minimum")))
        let now = formatter.date(from: "2026-03-09T04:15:00Z")!
        let autumn = formatter.date(from: "2026-11-02T04:55:00Z")!
        precondition(TicketClock.recentDays(at: now, in: zone) == ["2026-03-08", "2026-03-09"])
        precondition(TicketClock.recentDays(at: autumn, in: zone) == ["2026-10-31", "2026-11-01"])

        let december = formatter.date(from: "2026-12-31T23:59:59Z")!
        for seconds in [0.0, 0.2, 5, 60, 300, 600, 900, 1800] {
            let deadline = december.addingTimeInterval(seconds)
            let dates = TicketClock.deadlineComponents(deadline)
            let utc = dates.start.calendar!
            let end = utc.nextDate(after: deadline.addingTimeInterval(-1), matching: dates.end,
                                   matchingPolicy: .nextTimePreservingSmallerComponents)!
            let start = utc.nextDate(after: end, matching: dates.start,
                                     matchingPolicy: .nextTimePreservingSmallerComponents)!
            precondition((0..<1).contains(end.timeIntervalSince(deadline)))
            precondition(start.timeIntervalSince(end) == 1)
        }

        var events: [Entry] = []
        var tickets: [Ticket] = []
        let samples = [300, 600, 900, 1800, 80, 710, 300, 600]
        for (i, seconds) in samples.enumerated() {
            let time = now.addingTimeInterval(-Double(i * 86400 + 600))
            let id = String(i)
            let source = i == 1 ? "api" : "ios"
            events.append(Entry(id: "earned" + id, taskId: "1", ticketId: id, platform: source,
                                kind: "earned", at: time, seconds: seconds))
            events.append(Entry(id: "used" + id, taskId: "1", ticketId: id, platform: "mac",
                                kind: "used", at: time.addingTimeInterval(60), seconds: seconds))
            tickets.append(Ticket(id: id, taskId: "1", platform: source, seconds: seconds, earnedAt: time,
                                  usedAt: time.addingTimeInterval(60), expiresAt: time.addingTimeInterval(Double(seconds + 60)),
                                  usedOn: "mac", target: "example.com", targets: ["example.com": 30]))
        }
        let state = Snapshot(userId: "1", apiId: "test", timezone: zone.identifier, email: "test@example.com",
                             now: now, desktopAt: nil, tasks: [], tickets: tickets, reviews: [], events: events)
        var reviewState = state
        precondition(!reviewState.hasPhotoReviewer(at: now))
        reviewState.agentReviewerAt = now
        precondition(reviewState.hasPhotoReviewer(at: now.addingTimeInterval(86399)))
        precondition(!reviewState.hasPhotoReviewer(at: now.addingTimeInterval(86400)))
        let data = TicketInsights(state, device: "", period: 7)
        let preview = WeekSummary(state)
        precondition(preview.earned == data.earned && preview.used == data.used)
        precondition(preview.average == 627)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let midnight = calendar.startOfDay(for: now)
        let delayed = Snapshot(userId: "1", apiId: "", timezone: zone.identifier, email: "",
                               now: midnight.addingTimeInterval(-1), desktopAt: nil, tasks: [],
                               tickets: [], reviews: [], events: [
            Entry(id: "late", taskId: "1", ticketId: "other", platform: "mac",
                  kind: "earned", at: midnight, seconds: 60),
            Entry(id: "old", taskId: "1", ticketId: "older", platform: "ios",
                  kind: "earned", at: calendar.date(byAdding: .day, value: -7, to: midnight)!, seconds: 90)
        ], historyAsOf: midnight.addingTimeInterval(1))
        precondition(WeekSummary(delayed).earned == 60)
        precondition(TicketInsights(delayed, device: "", period: 7).earned == 60)
        let expired = Entry(id: "expired", taskId: "2", ticketId: "gone", platform: "ios",
                            kind: "earned", at: now, seconds: 30, taskTitle: "Task title")
        let old = Snapshot(userId: "1", apiId: "", timezone: zone.identifier, email: "", now: now,
                           desktopAt: nil, tasks: [], tickets: [], reviews: [], events: [expired])
        precondition(TicketInsights(old, device: "", period: 7).titles["2"] == "Task title")
        precondition(data.titles["1"] == L("Deleted habit", "Hábito excluído"))
        tickets[0].taskTitle = "Completed delivery"
        let planner = Snapshot(userId: "1", apiId: "test", timezone: zone.identifier, email: "test@example.com",
                               now: now, desktopAt: nil, tasks: [], tickets: tickets, reviews: [], events: events)
        precondition(TicketInsights(planner, device: "", period: 7).titles["1"] == "Completed delivery")
        precondition(data.days.count == 7)
        precondition(data.days.last?.earned == 300)
        // The spring transition puts the seventh 24-hour subtraction before the current week.
        let counts: [TicketMetal: Int] = [.copper: 1, .bronze: 1, .silver: 2, .gold: 1, .diamond: 1]
        precondition(data.timeline.count == 12 && data.countsUsed == counts && data.countsEarned == counts)
        precondition(data.targets["example.com"] == 180 && data.tasks["1"] == 4390)
        precondition(data.hours[0] == 1 && data.hours[23] == 5)
        precondition(abs(data.dailyAverage - 4390.0 / 420) < 1e-9)
        let mac = TicketInsights(state, device: "mac", period: 7)
        let ios = TicketInsights(state, device: "ios", period: 7)
        precondition(mac.used == 4390 && mac.earned == 0 && ios.earned == 3790 && ios.used == 0)
        precondition(ios.targets.isEmpty)
        let month = TicketInsights(state, device: "", period: 30)
        precondition(month.timeline.count == 16 && month.targets["example.com"] == 240)
        let allTime = TicketInsights(state, device: "", period: 0)
        precondition(allTime.days.count == 9 && allTime.earned == month.earned)
        let empty = TicketInsights(state, device: "other", period: 90)
        precondition(empty.days.count == 90 && empty.dailyAverage == 0 && empty.peakHour == nil)

        // Multiple top-ups share one ticket ID. They never count as selectable metals.
        let credits = [
            Entry(id: "first", taskId: "amethyst", ticketId: "bonus", platform: "amethyst",
                  kind: "earned", at: now.addingTimeInterval(-90), seconds: 12),
            Entry(id: "next", taskId: "amethyst", ticketId: "bonus", platform: "amethyst",
                  kind: "earned", at: now.addingTimeInterval(-30), seconds: 1800),
            Entry(id: "use", taskId: "amethyst", ticketId: "bonus", platform: "mac",
                  kind: "used", at: now, seconds: 1812)
        ]
        let bonus = Snapshot(userId: "1", apiId: "test", timezone: zone.identifier, email: "test@example.com",
                             now: now, desktopAt: nil, tasks: [], tickets: [], reviews: [], events: credits)
        let totals = TicketInsights(bonus, device: "", period: 7)
        precondition(totals.earned == 1812 && totals.used == 1812)
        precondition(totals.countsEarned == [.amethyst: 2] && totals.countsUsed == [.amethyst: 1])
        precondition(totals.titles["amethyst"] == TicketMetal.amethyst.name)
        print("Passed clock, calendar, DST, app totals, ticket types, device filters and empty data checks.")
    }
}
