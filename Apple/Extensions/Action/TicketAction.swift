import Foundation
import ManagedSettings

final class TicketAction: ShieldActionDelegate {
    private func respond(_ action: ShieldAction, _ reply: @escaping (ShieldActionResponse) -> Void) {
        guard action == .primaryButtonPressed else {
            reply(.close)
            return
        }
        TicketGroup.defaults.set(Date(), forKey: TicketGroup.openWallet)
        if #available(iOS 26.5, *) {
            reply(.openParentalControlsApp)
        } else {
            reply(.close)
        }
    }

    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }
}
