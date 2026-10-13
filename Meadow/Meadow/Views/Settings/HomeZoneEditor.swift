import SwiftUI
import MapKit

/// The map's scale, written on every frame of a pan or zoom and read only by
/// the circle overlay, so zooming re-renders the circle and nothing else.
@MainActor @Observable
private final class HomeMapScale {
    var metresPerPoint: CLLocationDistance = 0
}

/// Settings → Auto-plant → No-plant zone → Set Home. Apple Maps style: the
/// map moves under a fixed pin, a handle on the circle sets the radius, and
/// the search field finds an address, so Home can be set from anywhere.
struct HomeZoneEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var draft: HomeZoneDraft?
    @State private var camera: MapCameraPosition
    @State private var scale = HomeMapScale()
    @State private var search = HomeSearch()
    @State private var query = ""
    @State private var isSearching = false
    @State private var visibleRegion: MKCoordinateRegion?

    init(home: AutoPlantRule.HomeZone?) {
        let draft = home.map(HomeZoneDraft.init)
        _draft = State(initialValue: draft)
        _camera = State(initialValue: draft.map { Self.camera(on: $0.coordinate, radius: $0.radius) }
                        ?? .userLocation(fallback: .automatic))
        #if DEBUG
        if let text = ProcessInfo.processInfo.environment["MEADOW_HOME_SEARCH"] {
            _query = State(initialValue: text)
            _isSearching = State(initialValue: true)
        }
        #endif
    }

    private var radius: CLLocationDistance { draft?.radius ?? AutoPlantRule.HomeZone.defaultRadius }

    var body: some View {
        VStack(spacing: 0) {
            map
            controls
        }
        .navigationTitle("Set Home")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", role: .confirm, action: save).disabled(draft?.homeZone == nil)
            }
        }
        .searchable(text: $query, isPresented: $isSearching,
                    placement: .navigationBarDrawer(displayMode: .always), prompt: "Search for an address")
        .searchSuggestions { suggestions }
        .onChange(of: query, initial: true) { _, text in search.update(text, near: visibleRegion) }
        .toastSlotUnderBar()
    }

    // MARK: Map

    private var map: some View {
        GeometryReader { geometry in
            let centre = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            MapReader { proxy in
                Map(position: $camera, interactionModes: [.pan, .zoom]) {
                    UserAnnotation()
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll))
                .mapControlVisibility(.hidden)
                .onMapCameraChange(frequency: .continuous) { _ in
                    measure(proxy, around: centre)
                }
                .onMapCameraChange(frequency: .onEnd) { context in
                    visibleRegion = context.region
                    measure(proxy, around: centre)
                    placePin(proxy, at: centre)
                }
                .accessibilityHidden(true)
            }
            .overlay {
                if draft != nil {
                    HomeCircle(scale: scale, centre: centre, size: geometry.size, radius: radiusBinding)
                }
            }
            .overlay { HomePin().position(centre).allowsHitTesting(false) }
        }
    }

    /// Two points 100 pt apart at the pin give the map's scale wherever it is.
    private func measure(_ proxy: MapProxy, around centre: CGPoint) {
        let probe: CGFloat = 100
        guard let start = proxy.convert(centre, from: .local),
              let end = proxy.convert(CGPoint(x: centre.x + probe, y: centre.y), from: .local) else { return }
        scale.metresPerPoint = HomeZoneDraft.metresPerPoint(from: start, to: end, points: probe)
    }

    /// Home is wherever the pin is when the map comes to rest.
    private func placePin(_ proxy: MapProxy, at centre: CGPoint) {
        guard let coordinate = proxy.convert(centre, from: .local) else { return }
        if draft == nil {
            draft = HomeZoneDraft(latitude: coordinate.latitude, longitude: coordinate.longitude)
        } else {
            draft?.move(to: coordinate)
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.m) {
            HStack {
                Text("Radius")
                Spacer()
                Text(DistanceText.format(radius)).foregroundStyle(.secondary).monospacedDigit()
            }
            Slider(value: radiusBinding, in: HomeZoneDraft.radiusRange, step: HomeZoneDraft.radiusStep)
                .accessibilityLabel("Radius")
                .accessibilityValue(DistanceText.format(radius))
                .disabled(draft == nil)
            Text("Move the map to put the pin on Home, and drag the circle's edge to resize it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: useCurrentLocation) {
                Label("Use my current location", systemImage: "location.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .padding(Meadow.Space.l)
        .background(.bar)
    }

    @ViewBuilder private var suggestions: some View {
        Button(action: useCurrentLocation) {
            Label("Current Location", systemImage: "location.fill")
        }
        ForEach(search.completions, id: \.self) { completion in
            Button { choose(completion) } label: {
                VStack(alignment: .leading) {
                    Text(completion.title).foregroundStyle(.primary)
                    if !completion.subtitle.isEmpty {
                        Text(completion.subtitle).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .tint(.primary)
        }
        if search.failed, search.completions.isEmpty, !query.isEmpty {
            Text("No matches. Try a street and town.").foregroundStyle(.secondary)
        }
    }

    // MARK: Actions

    private var radiusBinding: Binding<Double> {
        Binding { radius } set: { draft?.radius = HomeZoneDraft.snapped($0) }
    }

    private func choose(_ completion: MKLocalSearchCompletion) {
        isSearching = false
        Task {
            guard let coordinate = await search.coordinate(of: completion) else {
                model.toasts.show("Maps could not find that place. Try another address.", symbol: "mappin.slash")
                return
            }
            moveHome(to: coordinate)
        }
    }

    private func useCurrentLocation() {
        isSearching = false
        guard let here = model.location.actionableCoordinate else {
            model.toasts.show("Waiting for an accurate location fix. Try again in a moment.", symbol: "location.slash")
            return
        }
        moveHome(to: here)
    }

    private func moveHome(to coordinate: CLLocationCoordinate2D) {
        if draft == nil {
            draft = HomeZoneDraft(latitude: coordinate.latitude, longitude: coordinate.longitude)
        } else {
            draft?.move(to: coordinate)
        }
        let target = Self.camera(on: coordinate, radius: radius)
        if reduceMotion { camera = target } else { withAnimation { camera = target } }
    }

    private func save() {
        guard let home = draft?.homeZone else { return }
        model.settings.autoPlantHome = home
        dismiss()
    }

    private static func camera(on centre: CLLocationCoordinate2D, radius: CLLocationDistance) -> MapCameraPosition {
        let span = HomeZoneDraft.span(showing: radius)
        return .region(MKCoordinateRegion(center: centre, latitudinalMeters: span, longitudinalMeters: span))
    }
}

/// The fixed pin at the map's centre. The map moves under it.
private struct HomePin: View {
    var body: some View {
        Image(systemName: "house.fill")
            .font(.body)
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(Color.accentColor, in: .circle)
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
            .accessibilityHidden(true)
    }
}

/// The no-plant circle around the pin, with a handle on its edge that sets
/// the radius. It is drawn in screen points from the map's scale, so it
/// follows a pan or zoom without the map re-rendering.
private struct HomeCircle: View {
    var scale: HomeMapScale
    var centre: CGPoint
    var size: CGSize
    @Binding var radius: CLLocationDistance

    private static let handle: CGFloat = 28

    var body: some View {
        let points = HomeZoneDraft.points(for: radius, metresPerPoint: scale.metresPerPoint)
        // The handle stays on screen even when the circle is wider than the map.
        let handleX = min(centre.x + points, size.width - Self.handle)
        ZStack {
            Circle()
                .fill(Color.accentColor.opacity(0.18))
                .stroke(Color.accentColor, lineWidth: 2)
                .frame(width: points * 2, height: points * 2)
                .position(centre)
                .allowsHitTesting(false)
            Circle()
                .fill(.white)
                .stroke(Color.accentColor, lineWidth: 3)
                .frame(width: Self.handle, height: Self.handle)
                .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
                .position(x: handleX, y: centre.y)
                .highPriorityGesture(drag)
                .sensoryFeedback(.selection, trigger: radius)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("No-plant zone")
        .accessibilityValue(DistanceText.format(radius))
        .accessibilityHint("Swipe up or down to change the radius.")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: radius = HomeZoneDraft.stepped(radius, by: 1)
            case .decrement: radius = HomeZoneDraft.stepped(radius, by: -1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("home.radiusHandle")
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                guard scale.metresPerPoint > 0 else { return }
                radius = HomeZoneDraft.radius(dragging: value.location, around: centre,
                                              metresPerPoint: scale.metresPerPoint)
            }
    }
}
