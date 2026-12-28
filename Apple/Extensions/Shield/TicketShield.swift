import ManagedSettings
import ManagedSettingsUI
import UIKit

final class TicketShield: ShieldConfigurationDataSource {
    private var ticket: ShieldConfiguration {
        let pt = TicketGroup.defaults.bool(forKey: TicketGroup.portuguese)
        let ink = UIColor(red: 0.082, green: 0.082, blue: 0.149, alpha: 1)
        let gold = UIColor(red: 1, green: 0.773, blue: 0.318, alpha: 1)
        // The system can override the primary label color with white.
        let indigo = UIColor(red: 0.345, green: 0.29, blue: 0.71, alpha: 1)
        let icon = UIImage(systemName: "ticket.fill", withConfiguration: UIImage.SymbolConfiguration(
            pointSize: 58, weight: .bold))?.withTintColor(gold, renderingMode: .alwaysOriginal)
        let subtitle: String
        let primary: String
        let secondary: String?
        if #available(iOS 26.5, *) {
            subtitle = pt ? "Escolha um bilhete para liberar seus apps. O tempo continua correndo mesmo se você sair."
                          : "Choose a ticket to unlock your apps. Time keeps running even if you leave."
            primary = pt ? "Ver bilhetes" : "See tickets"
            secondary = pt ? "Voltar ao foco" : "Stay focused"
        } else {
            subtitle = pt ? "Feche este app e abra o Doom Ticket para escolher um bilhete."
                          : "Close this app and open Doom Ticket to choose a ticket."
            primary = pt ? "Fechar este app" : "Close this app"
            secondary = nil
        }
        return ShieldConfiguration(
            backgroundColor: ink, icon: icon,
            title: .init(text: pt ? "Hora de usar um bilhete?" : "Time for a ticket?", color: .white),
            subtitle: .init(text: subtitle, color: .init(white: 0.83, alpha: 1)),
            primaryButtonLabel: .init(text: primary, color: .white),
            primaryButtonBackgroundColor: indigo,
            secondaryButtonLabel: secondary.map { .init(text: $0, color: .white) })
    }

    override func configuration(shielding application: Application) -> ShieldConfiguration { ticket }
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { ticket }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { ticket }
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { ticket }
}
