import Foundation

/// Only the signed desktop process can publish. The signed Helium helper
/// connects to a second, read-only Mach service scoped to the installing UID.
struct GuardUpdate: Codable, Equatable {
    let policy: BrowserPolicy
    let lockedUntil: Date?
}

enum GuardID {
    static let app = "com.igormirandasouza.doomticket"
    static let service = app + ".guard"
    static let agent = app + ".helium"
    static let directory = "/Library/Application Support/Doom Ticket Guard"
}

@objc protocol GuardIPC {
    func exchange(_ update: Data?, status: String, reply: @escaping (Data?, String) -> Void)
}

@MainActor
final class GuardChannel {
    private var connection: NSXPCConnection?
    private let agent: Bool

    init(agent: Bool) { self.agent = agent }

    func exchange(_ update: GuardUpdate?, status: String = "",
                  completion: @escaping (GuardUpdate?, String) -> Void) {
        let link: NSXPCConnection
        if let connection { link = connection }
        else {
            link = NSXPCConnection(machServiceName: agent ? GuardID.agent : GuardID.service, options: .privileged)
            link.remoteObjectInterface = NSXPCInterface(with: GuardIPC.self)
            link.setCodeSigningRequirement("anchor apple generic and identifier \"" + GuardID.service + "\"")
            link.resume()
            connection = link
        }

        let proxy = link.remoteObjectProxyWithErrorHandler { [weak self, weak link] _ in
            DispatchQueue.main.async {
                if let self, let link, self.connection === link {
                    self.connection = nil
                    link.invalidate()
                }
                completion(nil, "offline")
            }
        } as! GuardIPC
        let bytes = update.flatMap { try? JSONEncoder().encode($0) }
        proxy.exchange(bytes, status: status) { data, result in
            let current = data.flatMap { try? JSONDecoder().decode(GuardUpdate.self, from: $0) }
            DispatchQueue.main.async { completion(current, result) }
        }
    }
}
