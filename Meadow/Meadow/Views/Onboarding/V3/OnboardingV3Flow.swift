#if DEBUG
import MapKit
import CoreLocation
import SwiftUI

/// Onboarding v3: tour and account setup as one continuous flow over a
/// persistent world (`OnboardingV3World`). Beats 1 to 5 are interactive on
/// the demo world as a guest; 6 to 9 plant for real, make the account,
/// ask for notifications and land on the map.
struct OnboardingV3Flow: View {
    // Internal, not private: beats 6 to 9 live in `OnboardingV3Flow+Late`.
    @Environment(AppModel.self) var model
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(OnboardingV3Flag.serifKey) private var serif = OnboardingV3Flow.defaultSerif
    @State var machine = OnboardingV3Machine()
    @State var director = OnboardingV3CameraDirector()
    @State var demo = OnboardingV3Demo()
    /// Lifecycle beats playing on the demo markers, by seed.
    @State var beats: [UUID: MarkerBeat] = [:]
    @State var liveCamera = MapLiveCamera()
    /// True while "Walk there" plays.
    @State var isWalking = false
    /// "Log in" opens the existing sign-in page; there is no tour on it.
    @State var showsLogIn = false
    @State var session = OnboardingV3Session()
    /// The guest's city, for the welcome's drum to land on: only when
    /// location is already allowed; the welcome never asks for it.
    @State private var homeCity: String?
    @Namespace var thread

    var body: some View {
        if showsLogIn {
            SignInStep(onBack: { showsLogIn = false }, onAppleSignedIn: appleFinished)
        } else if session.needsEmailConfirmation {
            ConfirmEmailStep(email: session.draft.email.trimmingCharacters(in: .whitespacesAndNewlines),
                             onSignIn: { showsLogIn = true }, onStartAgain: session.startAgain)
        } else {
            flow
        }
    }

    private var flow: some View {
        let step = machine.step
        return ZStack {
            OnboardingV3World(director: director, step: step, demo: demo, beats: beats,
                              liveCamera: liveCamera, onTapSeed: tapSeed,
                              mine: .init(track: demo.chosenTrack, planting: session.planting,
                                          beat: session.plantBeat),
                              onPinMoved: { session.planting.movePin(to: $0) })

            // The account beat softens the map into a backdrop for a full
            // screen form; the map stays, so nothing reloads on either side.
            Rectangle().fill(.regularMaterial)
                .ignoresSafeArea()
                .opacity(step == .account ? 1 : 0)
                .allowsHitTesting(step == .account)
            if step == .welcome {
                OnboardingV3WelcomePanel(homeCity: homeCity, onApple: appleFinished,
                                         onTour: { act(.welcome) }, onLogIn: { showsLogIn = true })
                    .padding(.bottom, Meadow.Space.s)
                    .transition(Self.leaveFirst)
            } else {
            VStack(spacing: 0) {
                OnboardingV3Chrome(step: step, back: { machine.back() }, skip: { machine.skip() })
                if step == .account {
                    accountScreen
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .transition(stageTransition)
                } else {
                    beat(step)
                }
            }
            }
        }
        .gesture(backSwipe, including: step.allowsBack ? .all : .subviews)
        .sheet(isPresented: Binding(get: { step == .song }, set: { _ in })) {
            OnboardingV3SongSheet(chosen: demo.chosenTrack, choose: choose) { machine.advance() }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.5), value: machine)
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .bouncy(duration: 0.5, extraBounce: 0.1), value: demo)
        .sensoryFeedback(.impact(weight: .light), trigger: machine.step)
        .sensoryFeedback(.success, trigger: demo.isRevealed) { _, new in new }
        .sensoryFeedback(.success, trigger: demo.isCollected) { _, new in new }
        .sensoryFeedback(.increase, trigger: Int(demo.remaining / 50))
        .onChange(of: step) { old, new in
            logMove(from: old, to: new)
            moved(from: old, to: new)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background, !machine.isFinished else { return }
            model.analytics.log([Self.funnel.entry(.onboardingAbandoned, step: "\(machine.step)")])
        }
        .sensoryFeedback(.success, trigger: session.planting.isPlanted) { _, new in new }
        .alert("Something went wrong", isPresented: Binding(
            get: { session.failure != nil }, set: { if !$0 { session.failure = nil } })) {
            Button("OK") { session.failure = nil }
        } message: { Text(session.failure ?? "") }
        .task { await prepare() }
        .task { await findHomeCity() }
        .onAppear {
            model.analytics.log(.onboardingStarted, ["flow": .string("v3")])
            model.analytics.log(Self.funnel.moved(from: nil, to: "\(machine.step)", forward: true))
            if OnboardingV3Flag.takeReplay(), model.me != nil { machine.replaying() }
        }
        #if DEBUG
        .task { await runAutopilot() }
        #endif
    }

    // MARK: - Chrome (fixed across beats)

    /// Every beat but the account: what stands over the map, the caption
    /// and the call to action.
    @ViewBuilder private func beat(_ step: OnboardingV3Step) -> some View {
        VStack(spacing: 0) {
            accessory(step)
            Spacer(minLength: 0)
            stage(step)
                // Panels over the map hold real lists and fields: past
                // AX1 they truncate everything and cover the world.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .id(step)
                .transition(stageTransition)
            // The song beat says all this in its sheet.
            if step != .song {
                caption(step)
                    .id(step)
                    .transition(stepTransition)
                callToAction(step)
                    .padding(.horizontal, Meadow.margin)
                    .id(step)
                    .transition(stepTransition)
            }
        }
        .padding(.bottom, Meadow.Space.s)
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
                // On the walk only: once collected, the garden shows the song.
                if step == .walk, model.playingTrack != nil {
                    NowPlayingPill(isInline: false)
                        .padding(.horizontal, Meadow.Space.l)
                        .frame(height: 60)
                        .glassEffect(.regular, in: .capsule)
                        .padding(.horizontal, Meadow.margin)
                        .transition(.blurReplace.combined(with: .scale(0.6, anchor: .top)))
                }
            }
        case .plant, .account, .notifications, .land:
            lateStage(step)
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
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // The song and account beats need the room for their panels.
            if step != .song && step != .account {
                Text(step.subline)
                    .font(Meadow.subhead)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Meadow.inkSecondary)
            }
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.vertical, Meadow.Space.l)
        .frame(maxWidth: .infinity)
        // The world stays in view at the largest sizes: a caption that filled
        // the screen would bury the map it is about.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    @ViewBuilder private func callToAction(_ step: OnboardingV3Step) -> some View {
        if step >= .plant {
            lateCallToAction(step)
        } else if step == .walk && !demo.isRevealed {
            let distance = NearestSeed.coarsened(metres: demo.remaining,
                                                 azimuth: demo.bearingToTarget).distanceText()
            OnboardingV3CTA(title: isWalking ? "Walking · \(distance)" : "Walk there · \(distance)") {
                walkThere()
            }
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

    /// Text never overlaps: the old caption and button leave quickly, and
    /// the new ones come in once they have gone.
    private var stepTransition: AnyTransition {
        guard !reduceMotion else { return Self.leaveFirst }
        let edge: CGFloat = machine.direction == .forward ? 24 : -24
        return .asymmetric(
            insertion: AnyTransition(.blurReplace).combined(with: .offset(x: edge, y: 12))
                .animation(.smooth(duration: 0.4).delay(0.2)),
            removal: AnyTransition.opacity.animation(.easeOut(duration: 0.16)))
    }

    static let leaveFirst = AnyTransition.asymmetric(
        insertion: AnyTransition.opacity.animation(.easeInOut(duration: 0.25).delay(0.2)),
        removal: AnyTransition.opacity.animation(.easeOut(duration: 0.16)))

    /// The thing above the caption leaves quickly and the next one rises
    /// after it, so the garden tray never sits over the song search.
    private var stageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: AnyTransition.opacity.combined(with: .offset(y: 24))
                .animation(.smooth(duration: 0.45).delay(0.22)),
            removal: AnyTransition.opacity.combined(with: .scale(scale: 0.92)).animation(.easeOut(duration: 0.18)))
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
        if machine.direction == .back {
            restore(new)
            return
        }
        if new >= .plant {
            lateMoved(to: new)
            return
        }
        if old == .welcome && new == .flyIn {
            Task {
                await director.dive(to: .street, reduceMotion: reduceMotion) {
                    popSeeds(after: reduceMotion ? 0.1 : 0.35, except: demo.seeds.first?.id)
                }
            }
            return
        }
        // A map moved by hand drifts back to the beat's view.
        if director.isOffShot { director.recentre() }
        if new == .walk, !demo.isRevealed {
            withAnimation(.smooth(duration: 1.4)) { director.follow(walkFrame(), kind: .street) }
            return
        }
        director.go(to: new.shot, reduceMotion: reduceMotion)
        if new >= .song, model.player.nowPlaying?.id == demo.target?.track.id { model.player.stop() }
    }

    static let funnel = OnboardingFunnel(flow: .guided)

    /// The funnel's events for a beat change. The guest tour is the demo
    /// beats (fly-in to collect): it starts from the welcome and ends on the
    /// song beat, by walking it or by Skip.
    private func logMove(from old: OnboardingV3Step, to new: OnboardingV3Step) {
        let forward = machine.direction == .forward
        model.analytics.log(Self.funnel.moved(from: "\(old)", to: "\(new)", forward: forward))
        guard forward, machine.entry == .tour else { return }
        let flow: [String: Analytics.Value] = ["flow": .string("v3")]
        if old == .welcome { model.analytics.log(.onboardingTourStarted, flow) }
        if new == .song, old < .song {
            model.analytics.log(.onboardingTourDone, flow.merging(["skipped": .bool(old != .collect)]) { $1 })
        }
    }

    func choose(_ track: MusicTrack) {
        demo.choose(track)
        if track.previewURL != nil { model.player.play(track) }
    }

    /// Warms the dive's tiles and finds the demo seed's real song.
    private func prepare() async {
        async let warm: Void = director.warmUp(size: CGSize(width: 402, height: 874))
        async let routes: Void = findWalkingRoutes()
        let catalog = MusicCatalogFactory.catalog(for: .previewCatalog)
        // A demo without its song still walks and reveals; it only stays silent.
        if let found = try? await catalog.search(OnboardingV3Demo.demoQuery, limit: 5)
            .first(where: { $0.previewURL != nil }) {
            demo.useTrack(found)
        }
        await warm
        await routes
    }

    /// Asks MapKit for a real walking route to each demo seed while the
    /// welcome and the clouds are up. A route is kept only if it is honest
    /// (`OnboardingV3Demo.useRoute`); otherwise, or offline, the walk
    /// follows the hand-made route along Queens Quay.
    private func findWalkingRoutes() async {
        for seed in demo.seeds {
            let legs = OnboardingV3Demo.legs(to: seed.coordinate)
            var route: [CLLocationCoordinate2D] = []
            for (from, to) in zip(legs, legs.dropFirst()) {
                guard let leg = await Self.walkingRoute(from: from, to: to) else { route = []; break }
                route += route.isEmpty ? leg : Array(leg.dropFirst())
            }
            guard !route.isEmpty else { continue }
            demo.useRoute(route + [OnboardingV3Demo.end(at: seed.coordinate)], for: seed.id)
        }
    }

    private static func walkingRoute(from: CLLocationCoordinate2D,
                                     to: CLLocationCoordinate2D) async -> [CLLocationCoordinate2D]? {
        let request = MKDirections.Request()
        request.source = MKMapItem(location: CLLocation(latitude: from.latitude, longitude: from.longitude),
                                   address: nil)
        request.destination = MKMapItem(location: CLLocation(latitude: to.latitude, longitude: to.longitude),
                                        address: nil)
        request.transportType = .walking
        guard let line = try? await MKDirections(request: request).calculate().routes.first?.polyline else {
            return nil
        }
        var points = [CLLocationCoordinate2D](repeating: .init(), count: line.pointCount)
        line.getCoordinates(&points, range: NSRange(location: 0, length: line.pointCount))
        return points
    }

    /// One reverse geocode of a fix already in hand, never a prompt.
    private func findHomeCity() async {
        let status = model.location.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways,
              let here = model.location.currentCoordinate else { return }
        let places = await model.placeResolver.places(at: here)
        homeCity = places.last { $0.level == .city }?.name
    }

    private static var defaultSerif: Bool {
        ProcessInfo.processInfo.environment["MEADOW_ONBOARDING_FONT"] == "serif"
    }
}

#if DEBUG
extension OnboardingV3Flow {
    /// `MEADOW_AUTOPILOT=onboarding-v3`: walks every beat for recordings,
    /// doing what a person would: tap a mystery, hold to walk, collect,
    /// search and pick a song, a step back from the garden and from the
    /// plant, then plant, make the (mock)
    /// account, skip notifications and land.
    private func runAutopilot() async {
        guard Autopilot.scene == .onboardingV3 else { return }
        func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        await wait(4.5)
        machine.start(.tour)
        await wait(6.5)
        if let seed = demo.seeds.first { tapSeed(seed.id) }
        await wait(2.5)
        walkThere()
        await wait(6.5)
        await wait(4)
        machine.advance()
        await wait(2)
        collect()
        await wait(2.5)
        // Back shows the walk as it was left, the seed open on the map;
        // forward again collects it again.
        machine.back()
        await wait(3)
        machine.advance()
        await wait(1.5)
        collect()
        await wait(2)
        machine.advance()
        // The song step types and picks on its own (`OnboardingV3SongSheet`).
        await wait(10)
        machine.back()
        await wait(2.5)
        machine.advance()
        await wait(2.5)
        await autopilotLateBeats(wait)
    }
}
#endif
#endif
