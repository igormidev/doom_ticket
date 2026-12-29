import ActivityKit
import Foundation

struct TicketActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let deadline: Date
    }
    let start: Date
    let isPortuguese: Bool
    // Reopening the app mid-ticket can start the Live Activity with only seconds left.
    let ticketSeconds: Int?
    var isAmethyst: Bool?
}
