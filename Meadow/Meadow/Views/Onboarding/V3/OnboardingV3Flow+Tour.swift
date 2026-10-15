import CoreLocation
import SwiftUI

/// Beats 2 to 4 of `OnboardingV3Flow`: the mysteries, the walk and the collect.
extension OnboardingV3Flow {
    /// Under the bar: the seed compass while walking, and a way back to
    /// the beat's view once the map has been moved by hand.
    @ViewBuilder func accessory(_ step: OnboardingV3Step) -> some View {
        if step == .welcome {
            // The wordmark (the site's, Web/public/meadow-logo.svg; the app's
            // `MeadowLogo` set holds the Meadow+ mark), white over space.
            Image("MeadowWordmark")
                .resizable()
                .scaledToFit()
                .frame(height: 30)
                .padding(.top, Meadow.Space.xl)
                .accessibilityLabel("Meadow")
                .accessibilityAddTraits(.isHeader)
                .transition(Self.leaveFirst)
        }
        let recentres = director.isOffShot && (OnboardingV3Step.flyIn...OnboardingV3Step.plant).contains(step)
            && !session.planting.isMovingPin
        HStack(spacing: Meadow.Space.s) {
            Spacer()
            if recentres {
                Button { director.recentre() } label: {
                    Image(systemName: "location.viewfinder").font(.title3.weight(.semibold))
                        .frame(width: 48, height: 48)
                }
                .foregroundStyle(Meadow.ink)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Recentre the map")
                .transition(.scale.combined(with: .opacity))
            }
            if step == .walk, let target = demo.target {
                SeedCompassButton(state: compassState(target), camera: liveCamera) {}
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, Meadow.Space.l)
        .padding(.top, Meadow.Space.m)
        .animation(.smooth(duration: 0.3), value: recentres)
    }

    private func compassState(_ target: Seed) -> SeedCompass.State {
        guard !demo.isRevealed else { return .inRange(target) }
        // The walk goes along the waterfront toward the seed.
        return .pointing(NearestSeed.coarsened(metres: demo.remaining, azimuth: demo.bearingToTarget))
    }

    /// The mysteries pop in one after another as the camera lands.
    /// `landed` is already standing: the seed that fell through the clouds.
    func popSeeds(after delay: Double, except landed: UUID? = nil) {
        for (index, seed) in demo.seeds.enumerated() where seed.id != landed {
            play(MarkerBeat(kind: .enter, delay: delay + Double(index) * 0.14, isReduced: reduceMotion), on: seed.id)
        }
    }

    func play(_ beat: MarkerBeat, on id: UUID) {
        beats[id] = beat
        Task {
            try? await Task.sleep(for: .seconds(beat.delay + beat.duration + 0.05))
            if beats[id]?.id == beat.id { beats[id] = nil }
        }
    }

    /// The walk's one camera: from over the harbour, looking inland
    /// square to the shore, framing the whole walk (its start, the route
    /// and the target), so the walker and the seed are both seen the whole
    /// way and the camera never has to chase anyone.
    func walkFrame() -> OnboardingV3Pose {
        guard let target = demo.target, let route = demo.route,
              let start = demo.walkStartPoint else { return OnboardingV3Shot.street.pose }
        let total = OnboardingV3Demo.length(route)
        let walked = Swift.stride(from: total - (OnboardingV3Demo.walkStart - OnboardingV3Demo.revealRadius),
                                  through: total, by: 10)
            .map { OnboardingV3Demo.point(on: route, metres: $0) } + [start, target.coordinate]
        let lats = walked.map(\.latitude), lons = walked.map(\.longitude)
        let middle = CLLocationCoordinate2D(latitude: ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2,
                                            longitude: ((lons.min() ?? 0) + (lons.max() ?? 0)) / 2)
        let span = CLLocation(latitude: lats.min() ?? 0, longitude: lons.min() ?? 0)
            .distance(from: CLLocation(latitude: lats.max() ?? 0, longitude: lons.max() ?? 0))
        let heading = Self.lookingUpTheWalk
        let centre = OnboardingV3Demo.offset(middle, bearing: heading, metres: 40)
        return OnboardingV3Pose(latitude: centre.latitude, longitude: centre.longitude,
                                distance: max(1_100, span * 4.6), pitch: 45, heading: heading)
    }

    /// Looking inland from the water, square to the shore.
    static var lookingUpTheWalk: Double { OnboardingV3Demo.inlandBearing }

    /// Close on the found seed once it opens.
    func foundFrame() -> OnboardingV3Pose {
        guard let target = demo.target else { return OnboardingV3Shot.street.pose }
        let heading = Self.lookingUpTheWalk
        let centre = OnboardingV3Demo.offset(target.coordinate, bearing: heading, metres: 40)
        return OnboardingV3Pose(latitude: centre.latitude, longitude: centre.longitude, distance: 520,
                                pitch: 58, heading: heading)
    }

    /// How long the walk takes, start to reveal.
    static var walkDuration: Double { 4.2 }

    /// "Walk there": one tap, one continuous walk. The walker's dot is eased
    /// along the shore every frame under a fixed camera; the distance counts
    /// down with it, and the seed opens at 50 m. The frame updates go
    /// through a transaction without animation, so the flow's springs on
    /// `demo` never try to animate the dot between frames (that was the
    /// stepping and jitter).
    func walkThere() {
        guard !isWalking, demo.target != nil, !demo.isRevealed else { return }
        guard !reduceMotion else {
            if demo.walk(toRemaining: OnboardingV3Demo.revealRadius) { reveal() }
            return
        }
        isWalking = true
        let from = demo.remaining
        Task {
            let start = ContinuousClock.now
            var quiet = Transaction()
            quiet.disablesAnimations = true
            while !Task.isCancelled {
                let time = min(1, (ContinuousClock.now - start) / .seconds(Self.walkDuration))
                let metres = from + (OnboardingV3Demo.revealRadius - from) * Self.stride(time)
                var revealed = false
                withTransaction(quiet) { revealed = demo.walk(toRemaining: metres) }
                if revealed || time >= 1 { break }
                try? await Task.sleep(for: .milliseconds(16))
            }
            isWalking = false
            guard machine.step == .walk else { return }
            if !demo.isRevealed { demo.walk(toRemaining: OnboardingV3Demo.revealRadius) }
            reveal()
            withAnimation(.smooth(duration: 1.4)) { director.follow(foundFrame(), kind: .street) }
        }
    }

    /// A walker's pace: eases in from standing and slows only a little at
    /// the end, where the reveal takes over.
    static func stride(_ time: Double) -> Double {
        let ease = time < 0.5 ? 2 * time * time : 1 - pow(-2 * time + 2, 2) / 2
        return min(1, ease * 0.6 + time * 0.4)
    }

    func reveal() {
        guard let target = demo.target else { return }
        play(MarkerBeat(kind: .reveal, isReduced: reduceMotion, leadsWave: true), on: target.id)
        model.player.play(target.track, from: target)
    }

    func collect() {
        guard let id = demo.targetID, demo.collect() else { return }
        play(MarkerBeat(kind: .collected, isReduced: reduceMotion), on: id)
    }

    /// Back puts a beat as it was when the guest left it going forward: the
    /// demo undoes what later beats did (`OnboardingV3Demo.rewind`), and the
    /// camera and the song playing are derived from the beat and the demo,
    /// never from wherever the later beats left them.
    func restore(_ step: OnboardingV3Step) {
        demo.rewind(to: step)
        if director.isOffShot { director.recentre() }
        if step >= .plant {
            lateMoved(to: step)
            return
        }
        switch step {
        case .walk:
            let pose = demo.isRevealed ? foundFrame() : walkFrame()
            withAnimation(.smooth(duration: 1.4)) { director.follow(pose, kind: .street) }
        default:
            director.go(to: step.shot, reduceMotion: reduceMotion)
        }
        if let target = demo.target, demo.isRevealed, step <= .collect {
            if model.player.nowPlaying?.id != target.track.id { model.player.play(target.track, from: target) }
        } else if step <= .flyIn {
            model.player.stop()
        }
    }
}
