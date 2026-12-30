import Foundation

/// No credentials, account IDs, browsing history, task IDs or ticket IDs.
struct BrowserPolicy: Codable, Equatable {
    // Forged passes can exceed the largest individual reward. Keep wire
    // values within the server's four-digit date and JS safe integer range.
    static let durations = 1...253_402_300_799
    let sites: [String]
    let expires: Int64
    let available: [Int]
    let language: String
    let bonusSeconds: Int?
    // Absent in older policies and when no resumable balance exists.
    let bonusPaused: Bool?
    var canResumeBonus: Bool { bonusPaused == true && (bonusSeconds ?? 0) > 0 }

    init(sites: [String], until: Date?, available: [Int], language: String,
         bonusSeconds: Int? = nil, bonusPaused: Bool = false) {
        self.bonusSeconds = bonusSeconds
        self.bonusPaused = bonusPaused && (bonusSeconds ?? 0) > 0 ? true : nil
        self.sites = sites
        expires = Int64((until?.timeIntervalSince1970 ?? 0) * 1000)
        self.available = available.filter(Self.durations.contains).sorted()
        self.language = language
    }
}
