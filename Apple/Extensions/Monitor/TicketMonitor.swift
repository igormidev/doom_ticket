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
        guard let minutes = Int(event.rawValue), (1...1500).contains(minutes) else { return }
        TicketGroup.record(seconds: minutes * 60, activity: activity)
    }

    private func expireIfNeeded() {
        guard let deadline = TicketGroup.deadline, Date() >= deadline else { return }
        TicketGroup.lock()
        // Keep the deadline so a later callback can recover from a transient
        // storage failure. The host replaces it only for a new active ticket.
        // The monitor can be suspended as soon as its callback returns. Give
        // ActivityKit a bounded execution window after restoring restrictions.
        let finished = DispatchSemaphore(value: 0)
        ProcessInfo.processInfo.performExpiringActivity(withReason: "End expired ticket") { expired in
            if expired {
                finished.signal()
                return
            }
            Task.detached {
                defer { finished.signal() }
                for timer in Activity<TicketActivity>.activities where timer.content.state.deadline <= Date() {
                    await timer.end(timer.content, dismissalPolicy: .immediate)
                }
            }
            _ = finished.wait(timeout: .now() + 2)
        }
    }
}
