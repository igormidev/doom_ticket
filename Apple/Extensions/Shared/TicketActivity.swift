import ActivityKit
import Foundation

struct TicketActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let deadline: Date
    }
    let start: Date
    let isPortuguese: Bool
}
