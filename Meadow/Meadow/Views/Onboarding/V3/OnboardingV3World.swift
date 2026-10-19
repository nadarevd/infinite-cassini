#if DEBUG
import MapKit
import SwiftUI

/// The world behind every beat: a calm sky, and one long-lived map. Only the
/// foreground changes between beats; this view is never rebuilt, so the map
/// never reloads.
///
/// On the welcome the map waits over Toronto, hidden under the welcome's sky
/// (`OnboardingV3WelcomeSky`). "Take a quick tour" lifts that sky's cloud
/// band as the dive's clouds close (`OnboardingV3DiveVeil`), the camera is
/// put down at the street behind them, and they part over a city that has
/// already drawn. From then on the map is the whole screen, and on the map
/// beats it can be panned, pinched and turned.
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

    /// Where the first demo seed stands on screen once the camera is down
    /// behind the clouds: the seed falling through them lands exactly there.
    @State private var landing: CGPoint?

    /// On landing the sky dissolves and the map is the whole world.
    private var skyFades: Bool { step == .land }

    /// The welcome's sky stays up until the dive's clouds have closed over
    /// it and the camera has left the city for the street.
    private var showsWelcome: Bool { step == .welcome || (step == .flyIn && director.shot.kind == .city) }

    /// The map holds the welcome's frame (a square, lifted, as the globe
    /// had) until the camera is put down at the street behind the clouds:
    /// the tour after the welcome is drawn exactly as it was then, and its
    /// frame changes only where nobody can see it.
    private var holdsWelcomeFrame: Bool { director.shot.kind == .city && step <= .flyIn }

    var body: some View {
        GeometryReader { proxy in
        let size = proxy.size
        ZStack {
            map
                .frame(width: size.width, height: holdsWelcomeFrame ? size.width : size.height)
                .frame(width: size.width, height: size.height)
                .offset(y: holdsWelcomeFrame ? -size.height * 0.13 : 0)
                .ignoresSafeArea()
            if showsWelcome {
                OnboardingV3WelcomeSky(isLeaving: step != .welcome)
                    .transition(.identity)
            }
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
                .opacity(skyFades || showsWelcome ? 0 : 1)
                .allowsHitTesting(false)
            OnboardingV3DiveVeil(dive: director.dive, seed: demo.seeds.first, landing: landing)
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

    /// The beats where the map is theirs to explore.
    private var explores: Bool { (OnboardingV3Step.flyIn...OnboardingV3Step.plant).contains(step) }

    private var showsDemo: Bool { (OnboardingV3Step.flyIn...OnboardingV3Step.collect).contains(step) }

    /// Where the falling seed lands: the map's own projection of the
    /// first demo seed, once the street camera is down behind the clouds.
    private func projectLanding(_ proxy: MapProxy) {
        guard director.dive != .idle, !holdsWelcomeFrame, let seed = demo.seeds.first else { return }
        landing = proxy.convert(seed.coordinate, to: .local)
    }

    private var map: some View {
        @Bindable var director = director
        let modes: MapInteractionModes = mine.planting.isMovingPin ? [.pan]
            : explores && director.dive == .idle ? [.pan, .zoom, .rotate] : []
        return MapReader { proxy in
        Map(position: $director.position, interactionModes: modes) {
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
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .onMapCameraChange(frequency: .onEnd) { context in
            liveCamera.cameraSettled(heading: context.camera.heading)
            director.settled(at: OnboardingV3Pose(context.camera))
            if mine.planting.isMovingPin { onPinMoved(context.camera.centerCoordinate) }
            projectLanding(proxy)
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
            try? await Task.sleep(for: .seconds(flight.duration + 0.05))
            director.land(id)
        }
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
#endif
