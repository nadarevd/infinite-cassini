import MapKit
import SwiftUI

/// The world behind every beat: the fisheye sky, and one long-lived map seen
/// through it. Only the foreground changes between beats; this view is never
/// rebuilt, so the map never reloads and the camera never cuts.
///
/// On the welcome the map is a small globe held in a disc of the sky, whole,
/// with its edge showing. From the fly-in on, the disc opens to the whole
/// screen and the sky stays as a band at the top, fading into the map; a mist
/// at the bottom carries the caption.
struct OnboardingV3World: View {
    var director: OnboardingV3CameraDirector
    var step: OnboardingV3Step
    var demo: OnboardingV3Demo
    var beats: [UUID: MarkerBeat]
    var liveCamera: MapLiveCamera
    var onTapSeed: (UUID) -> Void
    var mine: Mine
    var onPinMoved: (CLLocationCoordinate2D) -> Void

    /// The guest's own seed on the map from beat 6.
    struct Mine {
        var track: MusicTrack?
        var planting: OnboardingV3Planting
        var beat: MarkerBeat?
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The welcome's globe is the satellite style: only it draws the whole
    /// Earth as a sphere in space at MapKit's furthest zoom (the standard
    /// style stays a flat map there). The disc is cut just inside its limb,
    /// so the sky meets the atmosphere and space never shows.
    static let discShare: CGFloat = 0.76

    private var showsGlobe: Bool { step == .welcome }

    /// The satellite globe stays on through the first half of the dive and
    /// hands over to Meadow's standard map over the city, whose tiles were
    /// warmed while the welcome was up. Swapped at the start, the standard
    /// map drew its empty loading grid at orbit height.
    @State private var usesImagery = true
    /// 0 to 1: the haze the camera passes through while the satellite globe
    /// hands over to the standard map, which hides the new style's first
    /// paint (it drew its empty loading grid for a second or two).
    @State private var haze: Double = 0

    /// On landing the sky dissolves and the map is the whole world.
    private var skyFades: Bool { step == .land }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let disc = size.width * Self.discShare
            let lift = -size.height * 0.13
            ZStack {
                FisheyeSkyView()
                // A square the phone's width on the welcome: MapKit fits its
                // most distant globe to the view, and in a tall view that
                // globe is wider than the screen.
                map
                    .frame(width: size.width, height: showsGlobe ? size.width : size.height)
                    .frame(width: size.width, height: size.height)
                    .offset(y: showsGlobe ? lift : 0)
                    .mask {
                        Circle()
                            .fill(RadialGradient(stops: [.init(color: .black, location: 0.9),
                                                         .init(color: .clear, location: 1)],
                                                 center: .center, startRadius: 0, endRadius: disc / 2))
                            .frame(width: disc, height: disc)
                            .scaleEffect(showsGlobe ? 1 : 5)
                            .offset(y: showsGlobe ? lift : 0)
                            .frame(width: size.width, height: size.height)
                            .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                                         .init(color: .black,
                                                               location: showsGlobe || skyFades ? 0 : 0.2)],
                                                 startPoint: .top, endPoint: .bottom))
                    }
                    .ignoresSafeArea()
                Meadow.paper.opacity(haze * 0.85).allowsHitTesting(false)
                if mine.planting.isMovingPin {
                    // The map moves under a fixed pin, as in Maps.
                    OnboardingV3MySeed(track: mine.track)
                        .offset(y: -MarkerGeometry.size.height / 2)
                        .allowsHitTesting(false)
                        .transition(.scale.combined(with: .opacity))
                }
                // The mist the caption sits in, as on the site's hero.
                LinearGradient(stops: [.init(color: Meadow.paper.opacity(0), location: 0.55),
                                       .init(color: Meadow.paper.opacity(0.92), location: 0.88)],
                               startPoint: .top, endPoint: .bottom)
                    .opacity(showsGlobe ? 0 : 1)
                    .allowsHitTesting(false)
                // The Reduce Motion cut happens behind this.
                Meadow.paper
                    .opacity(director.isVeiled ? 1 : 0)
                    .animation(.easeInOut(duration: OnboardingV3Flight.crossfadeDuration / 2),
                               value: director.isVeiled)
                    .allowsHitTesting(false)
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.3) : .smooth(duration: 1.1), value: showsGlobe)
            .animation(.easeInOut(duration: 1.2), value: skyFades)
        }
        .ignoresSafeArea()
    }

    private var showsDemo: Bool { (OnboardingV3Step.flyIn...OnboardingV3Step.collect).contains(step) }

    private var map: some View {
        @Bindable var director = director
        let modes: MapInteractionModes = mine.planting.isMovingPin ? [.pan] : []
        return Map(position: $director.position, interactionModes: modes) {
            if showsGlobe {
                ForEach(Array(TourFixtures.worldCities.prefix(12).enumerated()), id: \.offset) { index, city in
                    Annotation("", coordinate: city, anchor: .bottom) {
                        OnboardingV3Seed(cover: TourFixtures.globeCovers[index % TourFixtures.globeCovers.count])
                            .scaleEffect(0.8, anchor: .bottom)
                    }
                    .annotationTitles(.hidden)
                }
            }
            if step >= .plant, let spot = mine.planting.spot, !mine.planting.isMovingPin {
                Annotation("", coordinate: spot, anchor: MarkerGeometry.mapAnchorUnit) {
                    if mine.planting.isPlanted {
                        MarkerBeatPlayer(beat: mine.beat) { _ in OnboardingV3MySeed(track: mine.track) }
                            .padding(MarkerGeometry.mapOverhang)
                    } else {
                        UserDotView()
                    }
                }
                .annotationTitles(.hidden)
            }
            if showsDemo {
                // Beyond the seeds: another area with something in it.
                Annotation("", coordinate: OnboardingV3Demo.rustleCentre, anchor: .center) {
                    RustleAreaView(zoom: .street, radiusPoints: 80, isCovered: false,
                                   camera: liveCamera, burst: 0)
                }
                .annotationTitles(.hidden)
                ForEach(demo.seeds.filter(isOnMap)) { seed in
                    Annotation("", coordinate: seed.coordinate, anchor: MarkerGeometry.mapAnchorUnit) {
                        marker(seed)
                    }
                    .annotationTitles(.hidden)
                }
                if step == .walk, let walker = demo.walker() {
                    Annotation("", coordinate: walker, anchor: .center) { UserDotView() }
                        .annotationTitles(.hidden)
                }
            }
        }
        .mapStyle(usesImagery ? .imagery(elevation: .realistic)
                                : .standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .onMapCameraChange(frequency: .onEnd) { context in
            liveCamera.cameraSettled(heading: context.camera.heading)
            if mine.planting.isMovingPin { onPinMoved(context.camera.centerCoordinate) }
        }
        .mapCameraKeyframeAnimator(trigger: director.flightID) { initial in
            let start = OnboardingV3Pose(initial)
            let flight = director.flight ?? .init(style: .crossfade, duration: 0.01, waypoints: [], end: start)
            let poses = flight.style == .crossfade ? [start] : flight.samples(from: start)
            let step = flight.duration / Double(poses.count)
            KeyframeTrack(\MapCamera.centerCoordinate) {
                for pose in poses { LinearKeyframe(pose.coordinate, duration: step) }
            }
            KeyframeTrack(\MapCamera.distance) {
                for pose in poses { LinearKeyframe(pose.distance, duration: step) }
            }
            KeyframeTrack(\MapCamera.pitch) {
                for pose in poses { LinearKeyframe(pose.pitch, duration: step) }
            }
            KeyframeTrack(\MapCamera.heading) {
                for pose in poses { LinearKeyframe(pose.heading, duration: step) }
            }
        }
        .task(id: director.flightID) { await handOver() }
        .task(id: director.flightID) {
            guard let flight = director.flight, flight.style == .fly else { return }
            let id = director.flightID
            try? await Task.sleep(for: .seconds(flight.duration + 0.05))
            director.land(id)
        }
    }

    /// Satellite to standard, inside a haze: in at a third of the dive, the
    /// style changes at half, and the haze clears only after the camera has
    /// landed and the street has had a moment to draw.
    private func handOver() async {
        guard !showsGlobe, usesImagery, let flight = director.flight, flight.style != .drift else { return }
        guard flight.style == .fly else {
            // Reduce Motion: the veil already covers the cut.
            try? await Task.sleep(for: .seconds(flight.duration / 2))
            usesImagery = false
            return
        }
        try? await Task.sleep(for: .seconds(flight.duration * 0.3))
        withAnimation(.easeIn(duration: flight.duration * 0.2)) { haze = 1 }
        try? await Task.sleep(for: .seconds(flight.duration * 0.2))
        usesImagery = false
        try? await Task.sleep(for: .seconds(flight.duration * 0.5 + 0.9))
        withAnimation(.easeOut(duration: 0.9)) { haze = 0 }
    }

    /// A collected seed leaves the map once its pluck has played.
    private func isOnMap(_ seed: Seed) -> Bool {
        !(demo.isCollected && seed.id == demo.targetID && beats[seed.id] == nil)
    }

    private func marker(_ seed: Seed) -> some View {
        let isTarget = seed.id == demo.targetID
        let style = seed.planterMarkerSkin.definition.lifecycle ?? .sprout
        return MarkerBeatPlayer(beat: beats[seed.id], style: style) { frame in
            SeedMarkerView(seed: seed, visibility: isTarget && demo.isRevealed ? .revealed : .mystery,
                           isSelected: isTarget, turn: frame.face)
        }
        .padding(MarkerGeometry.mapOverhang)
        .onTapGesture { onTapSeed(seed.id) }
    }
}

/// A globe seed: the real marker with a tour cover.
struct OnboardingV3Seed: View {
    var cover: String

    var body: some View {
        MarkerView(skin: .matte, shape: .circle, state: MarkerState(), isSelected: false) {
            Image(cover).resizable().scaledToFill()
        }
    }
}
