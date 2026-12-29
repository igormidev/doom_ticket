import Foundation

/// No credentials, account IDs, browsing history, task IDs or ticket IDs.
struct BrowserPolicy: Codable, Equatable {
    let sites: [String]
    let expires: Int64
    let available: [Int]
    let language: String
    let bonusSeconds: Int?

    init(sites: [String], until: Date?, available: [Int], language: String, bonusSeconds: Int? = nil) {
        self.bonusSeconds = bonusSeconds
        self.sites = sites
        expires = Int64((until?.timeIntervalSince1970 ?? 0) * 1000)
        self.available = available.filter { (1...1800).contains($0) }.sorted()
        self.language = language
    }
}
