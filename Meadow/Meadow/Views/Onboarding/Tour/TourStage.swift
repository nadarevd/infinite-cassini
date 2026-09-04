import SwiftUI

/// What plays inside the tour's phone: a live map, the seed it opens, and the
/// garden it lands in. Reuses the app's own marker, row and artwork views, so
/// restyling those restyles the tour.
struct TourStage: View {
    @Bindable var director: TourDirector
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var mapReady = false

    var body: some View {
        TourPhone {
            GeometryReader { geo in
                ZStack {
                    mapLayer
                        .offset(y: -geo.size.height * director.mapLift)
                        .animation(Meadow.Motion.move(0.4), value: director.mapLift)
                    if director.scene == .garden { gardenLayer }
                    if director.scene == .explore { globeLayer }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .overlay(alignment: .bottom) { seedLayer }
            }
            .environment(\.colorScheme, .dark)   // the app's map is dark
        }
        // A tour is not decoration — describe what it's showing.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityDescription)
        .sensoryFeedback(.selection, trigger: director.scene)
        .sensoryFeedback(.impact(weight: .light), trigger: director.seedOpened)
    }

    private var accessibilityDescription: String {
        switch director.scene {
        case .plant:
            return "A map of downtown Toronto rotating around the CN Tower, with a song planted at its base."
        case .collect:
            return director.seedOpened
                ? "The seed is open, showing Love Maze by BTS with a collect button."
                : "Double tap the seed on the map to see what song is inside."
        case .garden:
            return "A garden of collected songs."
        case .explore:
            return "A slowly rotating globe with songs planted in cities on every continent."
        }
    }

    // MARK: - Map

    @ViewBuilder
    private var mapLayer: some View {
        ZStack {
            if director.mapUnavailable {
                fallbackMap
            } else {
                TourMapView(
                    center: director.cameraCenter,
                    distance: director.cameraDistance,
                    pitch: director.cameraPitch,
                    // A backgrounded app has no business spinning a map.
                    isOrbiting: director.isOrbiting(reduceMotion: reduceMotion)
                        && scenePhase == .active,
                    onFailure: { director.mapUnavailable = true },
                    onReady: { withAnimation(Meadow.Motion.enter(0.5)) { mapReady = true } })
                    .opacity(mapReady ? 1 : 0)

                // Held until MapKit has actually drawn. A grey tile grid is the
                // worst thing the tour could open on.
                if !mapReady { fallbackMap.transition(.opacity) }
            }

            // The camera looks at the hero seed, so it always renders dead
            // centre — no coordinate conversion needed for the one marker
            // that matters.
            heroMarker
        }
        .opacity(director.showsMap ? 1 : 0)
        .scaleEffect(director.showsMap ? 1 : 1.06)
        .animation(Meadow.Motion.move(0.42), value: director.scene)
        .overlay(alignment: .bottom) { if director.showsMap { chrome } }
    }

    private var heroMarker: some View {
        Button {
            director.openSeed()
        } label: {
            ZStack {
                if director.hintVisible { hintRing }
                SeedMarkerView(seed: TourFixtures.hero)
                    .scaleEffect(0.78)
            }
            .contentShape(Circle())
        }
        .accessibilityLabel("Open the planted seed")
        .accessibilityHidden(director.scene != .collect || director.seedOpened)
        .buttonStyle(.pressable)
        // NOT `.disabled` — SwiftUI dims a disabled button, which made the
        // marker look half-transparent over the map in every other scene.
        .allowsHitTesting(director.scene == .collect && !director.seedOpened)
        .offset(y: -6)
        .opacity(director.showsHeroMarker ? 1 : 0)
    }

    private var hintRing: some View {
        Circle()
            .stroke(Meadow.accent, lineWidth: 2)
            .frame(width: 46, height: 46)
            .scaleEffect(director.hintVisible ? 1.5 : 0.8)
            .opacity(director.hintVisible ? 0 : 0.9)
            .animation(reduceMotion ? nil
                       : .easeOut(duration: 1.4).repeatForever(autoreverses: false),
                       value: director.hintVisible)
            .allowsHitTesting(false)
    }

    /// A hint of the real app's furniture so the phone reads as Meadow and not
    /// a bare map.
    private var chrome: some View {
        HStack(spacing: 5) {
            ForEach(["map.fill", "leaf.fill", "chart.bar.xaxis", "person.crop.circle.fill"], id: \.self) { symbol in
                Image(systemName: symbol)
                    .font(.system(size: 9))
                    .foregroundStyle(symbol == "map.fill" ? Meadow.accent : .white.opacity(0.55))
                    .frame(width: 26, height: 22)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.bottom, 30)
        .allowsHitTesting(false)
    }

    /// Stands in when MapKit can't reach the network — a dead grey grid during
    /// onboarding is worse than no map at all.
    private var fallbackMap: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.09, green: 0.16, blue: 0.13),
                                    Color(red: 0.04, green: 0.07, blue: 0.06)],
                           startPoint: .top, endPoint: .bottom)
            ForEach(0..<7, id: \.self) { index in
                Circle()
                    .stroke(Meadow.accent.opacity(0.10), lineWidth: 1)
                    .frame(width: CGFloat(index) * 52, height: CGFloat(index) * 52)
            }
        }
    }

    // MARK: - Seed detail

    @ViewBuilder
    private var seedLayer: some View {
        if director.seedOpened, director.scene == .collect {
            TourSeedSheet(seed: TourFixtures.hero)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - Globe

    private var globeLayer: some View {
        TourGlobeStage(isSpinning: director.isOrbiting(reduceMotion: reduceMotion)
                       && scenePhase == .active)
            .overlay(alignment: .bottom) { chrome }
            .overlay(alignment: .bottomLeading) { mapsAttribution }
            .transition(.opacity)
    }

    /// The globe is skinned with a MapKit snapshot, and Apple requires the
    /// attribution wherever their map data is shown. `MKMapView` draws its own;
    /// a snapshot's has to be drawn by hand.
    private var mapsAttribution: some View {
        HStack(spacing: 2) {
            Image(systemName: "apple.logo")
            Text("Maps")
        }
        .font(.system(size: 9, weight: .medium))
        .foregroundStyle(.white.opacity(0.65))
        .padding(.leading, 14)
        .padding(.bottom, 10)
        .allowsHitTesting(false)
    }

    // MARK: - Garden

    private var gardenLayer: some View {
        TourGardenView()
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }
}
