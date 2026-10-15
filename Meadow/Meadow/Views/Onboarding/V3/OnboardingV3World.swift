import MapKit
import SwiftUI

/// The world behind every beat: a calm sky, and one long-lived map. Only the
/// foreground changes between beats; this view is never rebuilt, so the map
/// never reloads.
///
/// On the welcome the map is a small spinning globe held in the sky. "Take
/// a quick tour" closes clouds over it (`OnboardingV3DiveVeil`) while the
/// camera is put down at the street behind them; they part over a city that
/// has already drawn. From then on the map is the whole screen, and on the
/// map beats it can be panned, pinched and turned.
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
    /// Where the spinning globe faces, for fading its seeds at the limb.
    @State private var globeFace = OnboardingV3GlobeFace()

    /// The welcome's globe is the satellite style: only it draws the whole
    /// Earth as a sphere at MapKit's furthest zoom (the standard style stays
    /// a flat map there). The disc is cut at its limb, so the sky meets the
    /// atmosphere and space never shows; the seeds fade before the edge.
    static let discShare: CGFloat = 0.775

    /// The globe holds until the camera is put down behind the veil, so the
    /// map's frame, mask and style change only where nobody can see them.
    private var showsGlobe: Bool { director.shot.kind == .globe }

    /// On landing the sky dissolves and the map is the whole world.
    private var skyFades: Bool { step == .land }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let disc = size.width * Self.discShare
            let lift = -size.height * 0.13
            ZStack {
                OnboardingV3Sky()
                map
                    // A square the phone's width on the welcome: MapKit fits its
                    // most distant globe to the view, and in a tall view that
                    // globe is wider than the screen.
                    .frame(width: size.width, height: showsGlobe ? size.width : size.height)
                    .frame(width: size.width, height: size.height)
                    .offset(y: showsGlobe ? lift : 0)
                    .mask {
                        if showsGlobe {
                            Circle()
                                .fill(RadialGradient(stops: [.init(color: .black, location: 0.94),
                                                             .init(color: .clear, location: 1)],
                                                     center: .center, startRadius: 0, endRadius: disc / 2))
                                .frame(width: disc, height: disc)
                                .offset(y: lift)
                                .frame(width: size.width, height: size.height)
                        } else {
                            Rectangle()
                        }
                    }
                    .scaleEffect(diveScale, anchor: UnitPoint(x: 0.5, y: 0.5 + lift / size.height))
                    .ignoresSafeArea()
                if mine.planting.isMovingPin {
                    // The map moves under a fixed pin, as in Maps.
                    OnboardingV3MySeed(track: mine.track)
                        .offset(y: -MarkerGeometry.size.height / 2)
                        .allowsHitTesting(false)
                        .transition(.scale.combined(with: .opacity))
                }
                // A little paper at the top for the bar, and the mist the
                // caption sits in at the bottom, as on the site's hero.
                LinearGradient(stops: [.init(color: Meadow.paper.opacity(0.7), location: 0),
                                       .init(color: Meadow.paper.opacity(0), location: 0.14),
                                       .init(color: Meadow.paper.opacity(0), location: 0.55),
                                       .init(color: Meadow.paper.opacity(0.92), location: 0.88)],
                               startPoint: .top, endPoint: .bottom)
                    .opacity(showsGlobe || skyFades ? 0 : 1)
                    .allowsHitTesting(false)
                OnboardingV3DiveVeil(dive: director.dive)
                // The Reduce Motion cut happens behind this.
                Meadow.paper
                    .opacity(director.isVeiled ? 1 : 0)
                    .animation(.easeInOut(duration: OnboardingV3Flight.crossfadeDuration / 2),
                               value: director.isVeiled)
                    .allowsHitTesting(false)
            }
            .animation(.easeInOut(duration: 1.2), value: skyFades)
        }
        .ignoresSafeArea()
    }

    /// The globe swells toward the camera as the clouds close over it.
    private var diveScale: CGFloat {
        guard showsGlobe, director.dive == .covering, !reduceMotion else { return 1 }
        return 1.5
    }

    /// The beats where the map is theirs to explore.
    private var explores: Bool { (OnboardingV3Step.flyIn...OnboardingV3Step.plant).contains(step) }

    private var showsDemo: Bool { (OnboardingV3Step.flyIn...OnboardingV3Step.collect).contains(step) }

    private var map: some View {
        @Bindable var director = director
        let modes: MapInteractionModes = mine.planting.isMovingPin ? [.pan]
            : explores && director.dive == .idle ? [.pan, .zoom, .rotate] : []
        return Map(position: $director.position, interactionModes: modes) {
            if showsGlobe {
                ForEach(TourFixtures.worldSeeds) { seed in
                    Annotation("", coordinate: seed.coordinate, anchor: .bottom) {
                        OnboardingV3GlobeSeed(cover: seed.cover, coordinate: seed.coordinate, face: globeFace)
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
        .mapStyle(showsGlobe ? .imagery(elevation: .realistic)
                                : .standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .onMapCameraChange(frequency: .onEnd) { context in
            liveCamera.cameraSettled(heading: context.camera.heading)
            director.settled(at: OnboardingV3Pose(context.camera))
            if mine.planting.isMovingPin { onPinMoved(context.camera.centerCoordinate) }
        }
        .onMapCameraChange(frequency: .continuous) { context in
            // Only the globe's seeds read this, and only on the welcome.
            if showsGlobe { globeFace.centre = context.camera.centerCoordinate }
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
        .task(id: director.flightID) {
            guard let flight = director.flight, flight.style != .crossfade else { return }
            let id = director.flightID
            // A spin leg hands straight on to the next; a little early, so
            // the globe never comes to rest between legs.
            try? await Task.sleep(for: .seconds(flight.duration + (flight.style == .drift ? -0.02 : 0.05)))
            if flight.style == .drift { director.continueDrift(id) } else { director.land(id) }
        }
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

/// Where the welcome globe faces. Its own object so that, while the globe
/// spins, only the seeds that read it redraw.
@Observable
final class OnboardingV3GlobeFace {
    var centre = OnboardingV3Shot.globe.pose.coordinate
}

/// A seed on the spinning globe. It fades and sinks as it turns toward the
/// limb, so no marker is ever cut by the edge of the sphere or the disc; it
/// rises again as it comes round.
struct OnboardingV3GlobeSeed: View {
    var cover: String
    var coordinate: CLLocationCoordinate2D
    var face: OnboardingV3GlobeFace

    var body: some View {
        let shown = Self.visibility(of: coordinate, facing: face.centre)
        OnboardingV3Seed(cover: cover)
            .scaleEffect(0.7 * (0.6 + 0.4 * shown), anchor: .bottom)
            .opacity(shown)
    }

    /// 1 facing the camera, 0 from 72 degrees round the sphere: the marker
    /// stands up off the surface, so it must be gone well before the limb.
    static func visibility(of point: CLLocationCoordinate2D, facing centre: CLLocationCoordinate2D) -> Double {
        let angle = CLLocation(latitude: point.latitude, longitude: point.longitude)
            .distance(from: CLLocation(latitude: centre.latitude, longitude: centre.longitude)) / 6_371_000
        let degrees = angle * 180 / .pi
        return min(1, max(0, (72 - degrees) / 22))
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
