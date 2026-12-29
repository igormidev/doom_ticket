import Foundation
import Security
import LocalAuthentication

/// Only the logged-in user's signed desktop can configure the signed agent.
/// No XPC getter. The root network service has no role in this exchange.
final class WalletSessionStore: NSObject, NSXPCListenerDelegate, WalletPairing {
    private let listener = NSXPCListener(machServiceName: GuardID.pairing)
    private let key: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrAccount as String: "wallet",
        kSecAttrService as String: GuardID.agent,
        kSecUseAuthenticationContext as String: {
            let context = LAContext()
            context.interactionNotAllowed = true
            return context
        }()
    ]
    @MainActor var onChange: ((WalletSession?) -> Void)?

    func start() {
        listener.delegate = self
        listener.resume()
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection link: NSXPCConnection) -> Bool {
        guard link.effectiveUserIdentifier == getuid(),
              let requirement = WalletSession.requirement(GuardID.app) else { return false }
        link.setCodeSigningRequirement(requirement)
        link.exportedInterface = NSXPCInterface(with: WalletPairing.self)
        link.exportedObject = self
        link.resume()
        return true
    }

    func load() -> WalletSession? {
        var query = key
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(WalletSession.self, from: data)
    }

    @discardableResult
    func clear() -> Bool {
        let status = SecItemDelete(key as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    func configureWallet(_ data: Data?, reply: @escaping (Bool) -> Void) {
        DispatchQueue.main.async { [self] in
            guard let data else {
                onChange?(nil)
                reply(clear())
                return
            }
            guard data.count < 16384, let session = try? JSONDecoder().decode(WalletSession.self, from: data),
                  !session.token.isEmpty else { reply(false); return }
            var status = SecItemUpdate(key as CFDictionary, [kSecValueData: data] as CFDictionary)
            if status == errSecItemNotFound {
                var item = key
                item.removeValue(forKey: kSecUseAuthenticationContext as String)
                item[kSecValueData as String] = data
                item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                status = SecItemAdd(item as CFDictionary, nil)
            }
            if status == errSecSuccess { onChange?(session) }
            reply(status == errSecSuccess)
        }
    }
}
