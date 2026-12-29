import Foundation

/// Exported only after an explicit action. No credentials, account IDs,
/// browsing history, task IDs or ticket IDs are exposed to the extension.
struct BrowserPolicy: Encodable, Equatable {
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

    static var directory: URL {
        URL.applicationSupportDirectory.appending(path: "Doom Ticket/Browser", directoryHint: .isDirectory)
    }

    static func exportResources() throws {
        guard let source = Bundle.main.resourceURL?.appending(path: "Browser", directoryHint: .isDirectory),
              FileManager.default.fileExists(atPath: source.appending(path: "manifest.json").path)
        else { throw CocoaError(.fileNoSuchFile) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        for name in ["manifest.json", "worker.js", "ticket.html", "ticket.js", "ticket.css"] {
            try Data(contentsOf: source.appending(path: name)).write(to: directory.appending(path: name), options: .atomic)
        }
    }

    func write() throws {
        try JSONEncoder().encode(self).write(to: Self.directory.appending(path: "policy.json"), options: .atomic)
    }
}
