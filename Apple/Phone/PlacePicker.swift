import CoreLocation
import SwiftUI

/// Requests a fix only in response to a button tap. Continuous background
/// updates are reserved for an explicitly started timed visit.
@MainActor
final class PlaceLocator: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published private(set) var issue: String?
    @Published private(set) var needsSettings = false
    @Published private(set) var waiting = false
    private var continuous = false
    private var accuracy: CLLocationAccuracy = 50
    private var onFix: ((CLLocation) -> Void)?
    private var timeout: Task<Void, Never>?
    var running: Bool { onFix != nil }

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        manager.distanceFilter = kCLDistanceFilterNone
    }

    func start(continuous: Bool, accuracy: Double, onFix: @escaping (CLLocation) -> Void) {
        stop()
        self.onFix = onFix
        self.continuous = continuous
        self.accuracy = accuracy
        waiting = true
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else { locationManagerDidChangeAuthorization(manager) }
    }

    func stop() {
        timeout?.cancel()
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        waiting = false
        onFix = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let denied = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
        let approximate = manager.authorizationStatus != .notDetermined && manager.accuracyAuthorization == .reducedAccuracy
        needsSettings = denied || approximate
        if needsSettings {
            issue = L("Turn on Settings → Privacy & Security → Location Services. For Doom Ticket choose While Using the App, then enable Precise Location.",
                      "Em Ajustes → Privacidade e Segurança, ative Serviços de Localização. Para o Doom Ticket, escolha Durante o Uso do App e ative Localização Precisa.")
            stop()
            return
        }
        issue = nil
        guard onFix != nil, manager.authorizationStatus != .notDetermined else { return }
        manager.allowsBackgroundLocationUpdates = continuous
        manager.startUpdatingLocation()
        timeout?.cancel()
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard let self, !Task.isCancelled, self.waiting else { return }
            self.issue = L("No precise fix yet. Move near a window or outside and try again.",
                           "Ainda sem sinal preciso. Aproxime-se de uma janela ou saia ao ar livre e tente de novo.")
            self.stop()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last, let onFix, fix.horizontalAccuracy >= 0,
              abs(fix.timestamp.timeIntervalSinceNow) < 15 else { return }
        #if !targetEnvironment(simulator)
        if fix.sourceInformation?.isSimulatedBySoftware == true {
            issue = L("A real location is required.", "É necessário usar uma localização real.")
            stop()
            return
        }
        #endif
        guard fix.horizontalAccuracy <= accuracy else {
            issue = L("Waiting for a more precise signal…", "Aguardando um sinal mais preciso…")
            return
        }
        timeout?.cancel()
        waiting = false
        issue = nil
        if !continuous { stop() }
        onFix(fix)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .locationUnknown { return }
        issue = error.localizedDescription
        stop()
    }
}

struct LocationHelp: View {
    @ObservedObject var locator: PlaceLocator
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let issue = locator.issue {
            Label(issue, systemImage: "location.slash")
                .font(.callout).foregroundStyle(.orange)
            if locator.needsSettings {
                Button(L("Open Settings", "Abrir Ajustes")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        }
    }
}
