import ActivityKit
import DeviceActivity
import Foundation

final class TicketMonitor: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        expireIfNeeded()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        expireIfNeeded()
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        expireIfNeeded()
        guard activity.rawValue.hasPrefix(TicketGroup.usagePrefix),
              let minutes = Int(event.rawValue), (1...1500).contains(minutes) else { return }
        let taskID = String(activity.rawValue.dropFirst(TicketGroup.usagePrefix.count))
        TicketGroup.record(seconds: minutes * 60, taskID: taskID)
    }

    private func expireIfNeeded() {
        guard let deadline = TicketGroup.deadline, Date() >= deadline else { return }
        TicketGroup.lock()
        // Keep the deadline so a later callback can recover from a transient
        // storage failure. The host replaces it only for a new active ticket.
        Task {
            for timer in Activity<TicketActivity>.activities where timer.content.state.deadline <= Date() {
                await timer.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
