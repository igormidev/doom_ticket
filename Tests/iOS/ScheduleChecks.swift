import DeviceActivity
import Foundation

@main
struct ScheduleChecks {
    static func main() {
        let now = Date()
        for seconds in [5.2, 30, 60, 300, 600, 900, 1800] {
            let deadline = now.addingTimeInterval(seconds)
            let dates = TicketClock.deadlineComponents(deadline)
            let schedule = DeviceActivitySchedule(intervalStart: dates.start, intervalEnd: dates.end, repeats: true)
            guard let interval = schedule.nextInterval else { fatalError("Missing Screen Time schedule") }
            precondition(interval.contains(now))
            precondition(interval.duration == 86_399)
            precondition((0..<1).contains(interval.end.timeIntervalSince(deadline)))
        }
        print("DeviceActivitySchedule.nextInterval aligns with all requested expirations.")
    }
}
