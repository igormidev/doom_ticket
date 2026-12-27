import CoreLocation
import MapKit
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

struct PlacePicker: View {
    @Binding var latitude: Double
    @Binding var longitude: Double
    @Binding var radius: Double
    @StateObject private var locator = PlaceLocator()
    @State private var position: MapCameraPosition = .automatic
    @State private var query = ""
    @State private var matches: [MKMapItem] = []
    @State private var region: MKCoordinateRegion?
    @State private var searching = false
    @State private var issue: String?

    private var center: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                TextField(L("Place or address", "Local ou endereço"), text: $query)
                    .submitLabel(.search).onSubmit { search() }
                Button { search() } label: {
                    if searching { ProgressView() }
                    else { Image(systemName: "magnifyingglass") }
                }
                .accessibilityLabel(L("Find on map", "Buscar no mapa"))
                .disabled(searching || query.isEmpty)
            }
            if let issue { Text(issue).foregroundStyle(.secondary).font(.caption) }
            ForEach(matches.prefix(4), id: \.self) { item in
                Button {
                    select(item)
                } label: {
                    VStack(alignment: .leading) {
                        Text(item.name ?? "").font(.subheadline.bold())
                        Text(address(item)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            MapReader { proxy in
                Map(position: $position, interactionModes: [.pan, .zoom]) {
                    MapCircle(center: center, radius: max(radius, 10))
                        .foregroundStyle(Color.mint.opacity(0.24)).stroke(.mint, lineWidth: 2)
                    Marker(L("Your place", "Seu local"), coordinate: center)
                        .tint(.indigo)
                }
                .onMapCameraChange { region = $0.region }
                .onTapGesture { point in
                    guard let coordinate = proxy.convert(point, from: .local) else { return }
                    if (region?.span.latitudeDelta ?? 0) > 0.08 {
                        centerMap(coordinate)
                    } else {
                        latitude = coordinate.latitude
                        longitude = coordinate.longitude
                    }
                }
            }
            .frame(height: 235).clipShape(RoundedRectangle(cornerRadius: 18))
            Text(L("Tap the map to move the pin.", "Toque no mapa para mover o pino."))
                .font(.caption).foregroundStyle(.secondary)
            Button {
                locator.start(continuous: false, accuracy: 100) { fix in centerMap(fix.coordinate) }
            } label: {
                if locator.waiting { ProgressView() }
                else { Label(L("Use my location", "Usar minha localização"), systemImage: "location.fill") }
            }
            .disabled(locator.waiting)
            LocationHelp(locator: locator)
            HStack {
                Text(L("Radius", "Raio"))
                Slider(value: $radius, in: 25...1000, step: 25)
                Text("\(Int(radius)) m").monospacedDigit()
            }
        }
        .buttonStyle(.borderless)
        .onAppear {
            radius = min(1000, max(25, radius))
            if latitude != 0 || longitude != 0 { centerMap(center) }
            else { position = .region(.init(center: center, span: .init(latitudeDelta: 120, longitudeDelta: 220))) }
        }
        .onDisappear { locator.stop() }
    }

    private func search() {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !searching, !query.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        if let region { request.region = region }
        searching = true
        issue = nil
        Task {
            defer { searching = false }
            do {
                let response = try await MKLocalSearch(request: request).start()
                guard query == self.query.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                matches = response.mapItems
                if matches.count == 1, let match = matches.first { select(match) }
                if response.mapItems.isEmpty { issue = L("No places found.", "Nenhum local encontrado.") }
            } catch {
                matches = []
                issue = error.localizedDescription
            }
        }
    }

    private func address(_ item: MKMapItem) -> String {
        if #available(iOS 26, *) { return item.address?.fullAddress ?? "" }
        return item.placemark.title ?? ""
    }

    private func select(_ item: MKMapItem) {
        query = item.name ?? ""
        matches = []
        if #available(iOS 26, *) { centerMap(item.location.coordinate) }
        else { centerMap(item.placemark.coordinate) }
    }

    private func centerMap(_ coordinate: CLLocationCoordinate2D) {
        latitude = coordinate.latitude
        longitude = coordinate.longitude
        let span = max(500, radius * 3)
        withAnimation {
            position = .region(.init(center: coordinate, latitudinalMeters: span, longitudinalMeters: span))
        }
    }
}
