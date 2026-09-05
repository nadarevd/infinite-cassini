import SwiftUI

/// The world the tour is showing: a live map, the garden it lands in, and the
/// globe it ends on.
///
/// This fills the screen. There is no phone drawn around it on purpose — a mock
/// device inside a real one reads as a picture of the app, and the tour is
/// trying to say the opposite. The copy, the controls and the seed sheet float
/// over the top and belong to `OnboardingTourView`; the insets below are how
/// much room they need.
struct TourStage: View {
    var director: TourDirector
    /// Room the tour's headline occupies at the top.
    var topInset: CGFloat = 0
    /// Room the tour's dots, button or open sheet occupy at the bottom.
    var bottomInset: CGFloat = 0
    /// How much of that bottom the attribution is allowed to sit level with —
    /// the dots are centred, so the left of that row is free.
    var attributionRelief: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var seedAnchor = TourSeedAnchor()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                mapLayer
                if director.scene == .garden { gardenLayer }
                if director.scene == .explore { globeLayer }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .overlay(alignment: .bottomLeading) { attribution }
        }
        .environment(\.colorScheme, .dark)
        // A tour is not decoration — describe what it's showing.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityDescription)
        .sensoryFeedback(.selection, trigger: director.scene)
    }

    private var accessibilityDescription: String {
        switch director.scene {
        case .plant:
            return "A map of downtown Toronto turning around the CN Tower, with a song planted at its base."
        case .collect:
            return "The planted seed, open, showing Love Maze by BTS with a collect button."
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
            // Always behind the map rather than instead of it, so any moment
            // before tiles arrive shows the map's own night palette instead of
            // a different screen.
            nightField

            if !director.mapUnavailable {
                TourMapView(
                    center: director.cameraCenter,
                    seedCoordinate: TourFixtures.anchor,
                    seedAnchor: seedAnchor,
                    topInset: topInset,
                    bottomInset: max(bottomInset - attributionRelief, 0),
                    distance: director.cameraDistance,
                    pitch: director.cameraPitch,
                    // A backgrounded app has no business turning a map.
                    isOrbiting: director.isOrbiting(reduceMotion: reduceMotion)
                        && scenePhase == .active,
                    onFailure: { director.mapUnavailable = true },
                    // A later success clears an earlier failure: a tour that
                    // opened on a dropped connection should recover rather than
                    // stay on the placeholder for good.
                    onReady: { director.mapUnavailable = false })
            }

            TourSeedMarker(anchor: seedAnchor, isVisible: director.showsHeroMarker)
        }
        .opacity(director.showsMap ? 1 : 0)
        .scaleEffect(director.showsMap ? 1 : 1.06)
    }

    /// The map's own night sky, so the seam between screens is a shade rather
    /// than a hole.
    private var nightField: some View {
        LinearGradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.16),
                                Color(red: 0.04, green: 0.05, blue: 0.09)],
                       startPoint: .top, endPoint: .bottom)
    }

    // MARK: - Garden

    private var gardenLayer: some View {
        TourGardenView(topInset: topInset, bottomInset: bottomInset)
            .transition(.opacity.combined(with: .scale(scale: 0.98))
                .animation(Meadow.Motion.enter(0.28)))
    }

    // MARK: - Globe

    private var globeLayer: some View {
        TourGlobeStage(isSpinning: director.isOrbiting(reduceMotion: reduceMotion)
                       && scenePhase == .active)
            .transition(.opacity.animation(Meadow.Motion.enter(0.4).delay(0.08)))
    }

    /// Apple requires their attribution wherever their map data is shown.
    /// `MKMapView` draws its own; the globe is skinned from a snapshot, which
    /// does not, so that one is drawn here.
    @ViewBuilder
    private var attribution: some View {
        if director.scene == .explore {
            HStack(spacing: 2) {
                Image(systemName: "apple.logo")
                Text("Maps")
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.white.opacity(0.6))
            .padding(.leading, 20)
            .padding(.bottom, max(bottomInset - attributionRelief, 0) + 8)
            .allowsHitTesting(false)
        }
    }
}

/// The planted seed, hung on the map rather than on the screen.
///
/// Its own view so that the anchor moving every frame rebuilds a marker and not
/// the whole tour.
private struct TourSeedMarker: View {
    var anchor: TourSeedAnchor
    var isVisible: Bool

    @State private var height: CGFloat = 0

    var body: some View {
        if let point = anchor.point {
            SeedMarkerView(seed: TourFixtures.hero)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                // The pin's tip is its bottom edge, and that is what stands on
                // the coordinate — so it hangs above the point rather than
                // being centred on it.
                .position(x: point.x, y: point.y - height / 2)
                .opacity(isVisible ? 1 : 0)
                .allowsHitTesting(false)
        }
    }
}
