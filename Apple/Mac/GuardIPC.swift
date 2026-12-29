import Foundation
import Security

/// Only the signed desktop process can publish sites or change the lock.
/// A separate signed agent can update the balance of the current session.
struct GuardUpdate: Codable, Equatable {
    let policy: BrowserPolicy
    var lockedUntil: Date?
    var walletID: UUID?
    var serverTime: Date?
}

enum GuardID {
    static let app = "com.igormirandasouza.doomticket"
    static let service = app + ".guard"
    static let agent = app + ".helium"
    static let pairing = agent + ".pairing"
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

// The session goes directly from the signed desktop to the same team's signed
// user agent, never to the privileged daemon, its state file or a browser.
@objc protocol WalletPairing {
    func configureWallet(_ data: Data?, reply: @escaping (Bool) -> Void)
}

struct WalletSession: Codable, Equatable {
    let id: UUID
    let token: String

    static func requirement(_ identifier: String) -> String? {
        var code: SecCode?
        var signed: SecStaticCode?
        var info: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &signed) == errSecSuccess, let signed,
              SecCodeCopySigningInformation(signed, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let team = (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String,
              team.range(of: "^[A-Z0-9]{10}$", options: .regularExpression) != nil else { return nil }
        return "anchor apple generic and identifier \"\(identifier)\" and certificate leaf[subject.OU] = \"\(team)\""
    }

    @MainActor static func send(_ session: WalletSession?, completion: @escaping (Bool) -> Void) {
        guard let requirement = requirement(GuardID.agent) else { completion(false); return }
        let link = NSXPCConnection(machServiceName: GuardID.pairing)
        link.remoteObjectInterface = NSXPCInterface(with: WalletPairing.self)
        link.setCodeSigningRequirement(requirement)
        link.resume()
        let finish: (Bool) -> Void = { result in
            link.invalidate()
            DispatchQueue.main.async { completion(result) }
        }
        let proxy = link.remoteObjectProxyWithErrorHandler { _ in finish(false) } as! WalletPairing
        proxy.configureWallet(session.flatMap { try? JSONEncoder().encode($0) }, reply: finish)
    }
}
