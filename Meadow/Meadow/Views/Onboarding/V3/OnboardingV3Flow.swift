import CoreLocation
import SwiftUI

/// Onboarding v3: tour and account setup as one continuous flow over a
/// persistent world (`OnboardingV3World`). Beats 1 to 5 are interactive on
/// the demo world as a guest; 6 to 9 are still the shell.
struct OnboardingV3Flow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(OnboardingV3Flag.serifKey) private var serif = OnboardingV3Flow.defaultSerif
    @State private var machine = OnboardingV3Machine()
    @State private var director = OnboardingV3CameraDirector()
    @State private var demo = OnboardingV3Demo()
    /// Lifecycle beats playing on the demo markers, by seed.
    @State private var beats: [UUID: MarkerBeat] = [:]
    @State private var liveCamera = MapLiveCamera()
    @State private var isHolding = false
    /// "Log in" leaves v3 for the existing sign-in, which has no tour.
    @State private var showsLogIn = false
    @Namespace private var thread

    var body: some View {
        if showsLogIn {
            OnboardingFlow()
        } else {
            flow
        }
    }

    private var flow: some View {
        let step = machine.step
        return ZStack {
            OnboardingV3World(director: director, step: step, demo: demo, beats: beats,
                              liveCamera: liveCamera, onTapSeed: tapSeed)

            VStack(spacing: 0) {
                OnboardingV3Chrome(step: step, back: { machine.back() }, skip: { machine.skip() })
                accessory(step)
                Spacer(minLength: 0)
                stage(step)
                caption(step)
                    .id(step)
                    .transition(stepTransition)
                callToAction(step)
                    .padding(.horizontal, Meadow.margin)
                if step == .welcome {
                    welcomeActions.transition(.opacity)
                }
            }
            .padding(.bottom, Meadow.Space.s)
        }
        .gesture(backSwipe, including: step.allowsBack ? .all : .subviews)
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.5), value: machine)
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .bouncy(duration: 0.5, extraBounce: 0.1), value: demo)
        .sensoryFeedback(.impact(weight: .light), trigger: machine.step)
        .sensoryFeedback(.success, trigger: demo.isRevealed) { _, new in new }
        .sensoryFeedback(.success, trigger: demo.isCollected) { _, new in new }
        .sensoryFeedback(.increase, trigger: Int(demo.remaining / 50))
        .onChange(of: step) { old, new in moved(from: old, to: new) }
        .task(id: isHolding) { await walk() }
        .task { await prepare() }
        .onAppear { if !reduceMotion { director.drift() } }
        #if DEBUG
        .task { await runAutopilot() }
        #endif
    }

    // MARK: - Chrome (fixed across beats)

    /// Under the bar: the seed compass while walking.
    @ViewBuilder private func accessory(_ step: OnboardingV3Step) -> some View {
        if step == .walk, let target = demo.target {
            HStack {
                Spacer()
                SeedCompassButton(state: compassState(target), camera: liveCamera) {}
                    .transition(.scale.combined(with: .opacity))
            }
            .padding(.horizontal, Meadow.Space.l)
            .padding(.top, Meadow.Space.m)
        }
    }

    private func compassState(_ target: Seed) -> SeedCompass.State {
        guard !demo.isRevealed else { return .inRange(target) }
        // Due north: the walk goes up Yonge toward the seed.
        return .pointing(NearestSeed.coarsened(metres: demo.remaining, azimuth: 0))
    }

    // MARK: - Foreground (the only thing that changes)

    /// What stands above the caption on this beat.
    @ViewBuilder private func stage(_ step: OnboardingV3Step) -> some View {
        switch step {
        case .walk, .collect:
            VStack(spacing: Meadow.Space.m) {
                if step == .collect, let target = demo.target {
                    OnboardingV3FoundSeed(seed: target, isCollected: demo.isCollected, thread: thread)
                }
                if model.playingTrack != nil {
                    NowPlayingPill(isInline: false)
                        .padding(.horizontal, Meadow.Space.l)
                        .frame(height: 60)
                        .glassEffect(.regular, in: .capsule)
                        .padding(.horizontal, Meadow.margin)
                        .transition(.blurReplace.combined(with: .scale(0.6, anchor: .top)))
                }
            }
        case .song:
            OnboardingV3SongStep(chosen: demo.chosenTrack, choose: choose) {
                OnboardingV3MySeed(track: demo.chosenTrack).matchedGeometryEffect(id: "mine", in: thread)
            }
        case .plant, .account, .notifications, .land:
            OnboardingV3MySeed(track: demo.chosenTrack)
                .matchedGeometryEffect(id: "mine", in: thread)
                .scaleEffect(1.3).padding(.bottom, Meadow.Space.xl)
        default:
            EmptyView()
        }
    }

    /// The caption: a headline and one line, no card.
    private func caption(_ step: OnboardingV3Step) -> some View {
        VStack(spacing: Meadow.Space.s) {
            Text(step.headline)
                .font(OnboardingV3Flag.headline(serif: serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(Meadow.ink)
            if step != .song {
                Text(step.subline)
                    .font(Meadow.subhead)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Meadow.inkSecondary)
            }
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.vertical, Meadow.Space.l)
        .frame(maxWidth: .infinity)
        // Over the welcome's bright sky the caption sits in a soft haze, the
        // way the site's hero text sits in its mist; no card.
        .background {
            if step == .welcome {
                Capsule().fill(Meadow.paper.opacity(0.6)).blur(radius: 28)
            }
        }
    }

    @ViewBuilder private func callToAction(_ step: OnboardingV3Step) -> some View {
        if step == .walk && !demo.isRevealed {
            OnboardingV3HoldButton(title: "Hold to walk", detail: NearestSeed.coarsened(
                metres: demo.remaining, azimuth: 0).distanceText(), progress: demo.walkProgress,
                isHolding: $isHolding)
        } else {
            OnboardingV3CTA(title: title(for: step)) { act(step) }
        }
    }

    private func title(for step: OnboardingV3Step) -> String {
        switch step {
        case .walk: "Continue"
        case .collect where demo.isCollected: "Continue"
        case .song: demo.chosenTrack == nil ? "Choose later" : "Plant this song"
        default: step.callToAction
        }
    }

    private var welcomeActions: some View {
        VStack(spacing: Meadow.Space.s) {
            AppleSignInButton(onFinished: { machine.start(.apple) }, adaptsToScheme: true)
            Button("I have an account. Log in") { showsLogIn = true }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Meadow.link)
                .frame(height: 44)
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.top, Meadow.Space.s)
    }

    private var stepTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let edge: CGFloat = machine.direction == .forward ? 24 : -24
        return .asymmetric(insertion: AnyTransition(.blurReplace).combined(with: .offset(x: edge, y: 12)),
                           removal: AnyTransition(.blurReplace).combined(with: .offset(x: -edge, y: -12)))
    }

    private var backSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard value.startLocation.x < 40, value.translation.width > 80 else { return }
                machine.back()
            }
    }

    // MARK: - Actions

    private func act(_ step: OnboardingV3Step) {
        switch step {
        case .welcome: machine.start(.tour)
        case .flyIn:
            demo.targetNearest()
            machine.advance()
        case .collect where !demo.isCollected: collect()
        default: machine.advance()
        }
    }

    private func tapSeed(_ id: UUID) {
        guard machine.step == .flyIn else { return }
        demo.target(id)
        machine.advance()
    }

    private func moved(from old: OnboardingV3Step, to new: OnboardingV3Step) {
        if new == .song || new < .walk { isHolding = false }
        if old == .welcome && new == .flyIn {
            Task {
                await director.waitUntilWarm(timeout: .seconds(2.5))
                director.go(to: .street, reduceMotion: reduceMotion)
                popSeeds(after: reduceMotion ? 0.4 : 2.9)
            }
            return
        }
        if new == .walk, !demo.isRevealed, let walker = demo.walker() {
            director.follow(walkPose(walker), kind: .street)
            return
        }
        director.go(to: new.shot, reduceMotion: reduceMotion)
        if new >= .song, model.player.nowPlaying?.id == demo.target?.track.id { model.player.stop() }
    }

    /// The mysteries pop in one after another as the camera lands.
    private func popSeeds(after delay: Double) {
        for (index, seed) in demo.seeds.enumerated() {
            play(MarkerBeat(kind: .enter, delay: delay + Double(index) * 0.14, isReduced: reduceMotion), on: seed.id)
        }
    }

    private func play(_ beat: MarkerBeat, on id: UUID) {
        beats[id] = beat
        Task {
            try? await Task.sleep(for: .seconds(beat.delay + beat.duration + 0.05))
            if beats[id]?.id == beat.id { beats[id] = nil }
        }
    }

    private func walkPose(_ walker: CLLocationCoordinate2D) -> OnboardingV3Pose {
        // Looking up the street from behind the walker, with the walker and
        // the seed both in frame: the view closes in as the gap does.
        let gap = demo.remaining
        let centre = MockFixtures.offset(walker, east: 0, north: gap * 0.55)
        return OnboardingV3Pose(latitude: centre.latitude, longitude: centre.longitude,
                                distance: max(380, gap * 1.7), pitch: 58, heading: 0)
    }

    /// While the walk is held: 15 steps a second, the camera gliding along.
    private func walk() async {
        let tick = 1.0 / 15
        while isHolding, !Task.isCancelled {
            let revealed = demo.walk(seconds: tick)
            if let walker = demo.walker() {
                withAnimation(.linear(duration: tick)) { director.follow(walkPose(walker), kind: .street) }
            }
            if revealed {
                isHolding = false
                reveal()
                return
            }
            try? await Task.sleep(for: .seconds(tick))
        }
    }

    private func reveal() {
        guard let target = demo.target else { return }
        play(MarkerBeat(kind: .reveal, isReduced: reduceMotion, leadsWave: true), on: target.id)
        model.player.play(target.track, from: target)
    }

    private func collect() {
        guard let id = demo.targetID, demo.collect() else { return }
        play(MarkerBeat(kind: .collected, isReduced: reduceMotion), on: id)
    }

    private func choose(_ track: MusicTrack) {
        demo.choose(track)
        if track.previewURL != nil { model.player.play(track) }
    }

    /// Warms the dive's tiles and finds the demo seed's real song.
    private func prepare() async {
        async let warm: Void = director.warmUp(size: CGSize(width: 402, height: 874))
        let catalog = MusicCatalogFactory.catalog(for: .previewCatalog)
        // A demo without its song still walks and reveals; it only stays silent.
        if let found = try? await catalog.search(OnboardingV3Demo.demoQuery, limit: 5)
            .first(where: { $0.previewURL != nil }) {
            demo.useTrack(found)
        }
        await warm
    }

    private static var defaultSerif: Bool {
        ProcessInfo.processInfo.environment["MEADOW_ONBOARDING_FONT"] == "serif"
    }
}

#if DEBUG
extension OnboardingV3Flow {
    /// `MEADOW_AUTOPILOT=onboarding-v3`: walks every beat for recordings,
    /// doing what a person would: tap a mystery, hold to walk, collect,
    /// search and pick a song, one step back, then on to the end.
    private func runAutopilot() async {
        guard Autopilot.scene == .onboardingV3 else { return }
        director.userCoordinate = CLLocationCoordinate2D(latitude: 43.6465, longitude: -79.4637)
        func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        await wait(4.5)
        machine.start(.tour)
        await wait(6.5)
        if let seed = demo.seeds.first { tapSeed(seed.id) }
        await wait(2.5)
        isHolding = true
        await wait(6.5)
        await wait(4)
        machine.advance()
        await wait(2)
        collect()
        await wait(2.5)
        machine.advance()
        // The song step types and picks on its own (`OnboardingV3SongStep`).
        await wait(10)
        machine.back()
        await wait(2.5)
        machine.advance()
        await wait(2.5)
        for _ in 0..<3 {
            machine.advance()
            await wait(3)
        }
    }
}
#endif
