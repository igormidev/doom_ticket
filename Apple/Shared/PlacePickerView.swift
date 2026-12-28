import MapKit
import SwiftUI

struct PlacePicker: View {
    @Binding var latitude: Double
    @Binding var longitude: Double
    @Binding var radius: Double
    @Binding var query: String
    #if os(iOS)
    @StateObject private var locator = PlaceLocator()
    #endif
    @State private var position: MapCameraPosition
    @State private var radiusRange: ClosedRange<Double>
    @State private var matches: [MKMapItem] = []
    @State private var region: MKCoordinateRegion?
    @State private var activeSearch: MKLocalSearch?
    @State private var issue: String?
    @FocusState private var typing: Bool

    init(latitude: Binding<Double>, longitude: Binding<Double>, radius: Binding<Double>, query: Binding<String>) {
        _latitude = latitude
        _longitude = longitude
        _radius = radius
        _query = query

        // Frame the existing place without touching the draft's bindings.
        let center = CLLocationCoordinate2D(latitude: latitude.wrappedValue, longitude: longitude.wrappedValue)
        let meters = radius.wrappedValue
        let initial = center.latitude == 0 && center.longitude == 0
            ? MKCoordinateRegion(center: center, span: .init(latitudeDelta: 120, longitudeDelta: 220))
            : Self.region(around: center, radius: meters)
        _position = State(initialValue: .region(initial))
        // The API allows saved distances outside the new-task slider's usual range.
        _radiusRange = State(initialValue: min(25, meters)...max(1000, meters))
    }

    private var center: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    private var searchText: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                TextField(L("Place or address", "Local ou endereço"), text: $query)
                    .accessibilityIdentifier("place.search")
                    .focused($typing)
                    .submitLabel(.search).onSubmit { search() }
                    .onChange(of: query) { clearSearch() }
                Button { search() } label: {
                    if activeSearch != nil { ProgressView().controlSize(.small) }
                    else { Image(systemName: "magnifyingglass") }
                }
                .accessibilityLabel(L("Find on map", "Buscar no mapa"))
                .disabled(activeSearch != nil || searchText.isEmpty)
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
                    .multilineTextAlignment(.leading)
                }
            }
            MapReader { proxy in
                Map(position: $position, interactionModes: [.pan, .zoom]) {
                    MapCircle(center: center, radius: radius)
                        .foregroundStyle(Color.mint.opacity(0.24)).stroke(.mint, lineWidth: 2)
                    Marker(L("Your place", "Seu local"), coordinate: center)
                        .tint(.indigo)
                }
                .accessibilityIdentifier("place.map")
                .onMapCameraChange { region = $0.region }
                .simultaneousGesture(SpatialTapGesture().onEnded { tap in
                    guard let coordinate = proxy.convert(tap.location, from: .local) else { return }
                    let zoom = (region?.span.latitudeDelta ?? 0) > 0.08 || (latitude == 0 && longitude == 0)
                    movePin(to: coordinate, zoom: zoom)
                })
            }
            .frame(height: 235).clipShape(RoundedRectangle(cornerRadius: 18))
            #if os(iOS)
            Text(L("Tap the map to move the pin.", "Toque no mapa para mover o pino."))
                .font(.caption).foregroundStyle(.secondary)
            Button {
                clearSearch()
                typing = false
                locator.start(continuous: false, accuracy: 100) { fix in movePin(to: fix.coordinate) }
            } label: {
                if locator.waiting { ProgressView() }
                else { Label(L("Use my location", "Usar minha localização"), systemImage: "location.fill") }
            }
            .disabled(locator.waiting)
            LocationHelp(locator: locator)
            #else
            Text(L("Click the map to move the pin.", "Clique no mapa para mover o pino."))
                .font(.caption).foregroundStyle(.secondary)
            #endif
            HStack {
                Text(L("Radius", "Raio"))
                Slider(value: $radius, in: radiusRange, step: radiusRange == 25...1000 ? 25 : 1)
                    #if os(macOS)
                    .labelsHidden()
                    #endif
                    .accessibilityIdentifier("place.radius")
                    .accessibilityLabel(L("Radius", "Raio"))
                    .accessibilityValue("\(radius.formatted()) m")
                Text("\(radius.formatted()) m").monospacedDigit().fixedSize()
            }
        }
        .buttonStyle(.borderless)
        .onDisappear {
            clearSearch()
            #if os(iOS)
            locator.stop()
            #endif
        }
    }

    private func clearSearch() {
        activeSearch?.cancel()
        activeSearch = nil
        matches = []
        issue = nil
    }

    private func search() {
        guard activeSearch == nil, !searchText.isEmpty else { return }
        typing = false
        #if os(iOS)
        locator.stop()
        #endif
        // An edit may move the task to another city. Don't bias the search
        // toward the old pin's small map region.
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchText
        let search = MKLocalSearch(request: request)
        activeSearch = search
        issue = nil
        Task {
            do {
                let response = try await search.start()
                guard activeSearch === search else { return }
                activeSearch = nil
                matches = response.mapItems
                if matches.count == 1, let match = matches.first { select(match) }
                if response.mapItems.isEmpty { issue = L("No places found.", "Nenhum local encontrado.") }
            } catch {
                guard activeSearch === search else { return }
                activeSearch = nil
                matches = []
                issue = error.localizedDescription
            }
        }
    }

    private func address(_ item: MKMapItem) -> String {
        if #available(iOS 26, macOS 26, *) { return item.address?.fullAddress ?? "" }
        return item.placemark.title ?? ""
    }

    private func select(_ item: MKMapItem) {
        if #available(iOS 26, macOS 26, *) { movePin(to: item.location.coordinate, name: item.name) }
        else { movePin(to: item.placemark.coordinate, name: item.name) }
    }

    private func movePin(to coordinate: CLLocationCoordinate2D, name: String? = nil, zoom: Bool = true) {
        guard CLLocationCoordinate2DIsValid(coordinate) else { return }
        #if os(iOS)
        locator.stop()
        #endif
        typing = false
        clearSearch()
        query = name ?? ""
        latitude = coordinate.latitude
        longitude = coordinate.longitude
        if zoom {
            withAnimation { position = .region(Self.region(around: coordinate, radius: radius)) }
        }
    }

    private static func region(around coordinate: CLLocationCoordinate2D, radius: Double) -> MKCoordinateRegion {
        let span = max(500, radius * 3)
        return .init(center: coordinate, latitudinalMeters: span, longitudinalMeters: span)
    }
}
