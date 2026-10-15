import CoreLocation
import SwiftUI

/// Beats 2 to 4 of `OnboardingV3Flow`: the mysteries, the walk and the collect.
extension OnboardingV3Flow {
    /// Under the bar: the seed compass while walking, and a way back to
    /// the beat's view once the map has been moved by hand.
    @ViewBuilder func accessory(_ step: OnboardingV3Step) -> some View {
        let recentres = director.isOffShot && (OnboardingV3Step.flyIn...OnboardingV3Step.song).contains(step)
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
        return .pointing(NearestSeed.coarsened(metres: demo.remaining, azimuth: OnboardingV3Demo.walkBearing))
    }

    /// The mysteries pop in one after another as the camera lands.
    func popSeeds(after delay: Double) {
        for (index, seed) in demo.seeds.enumerated() {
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

    func walkPose(_ walker: CLLocationCoordinate2D) -> OnboardingV3Pose {
        walkPose(walker, gap: demo.remaining)
    }

    func walkPose(_ walker: CLLocationCoordinate2D, gap: Double) -> OnboardingV3Pose {
        // Looking along the waterfront from behind the walker, with the
        // walker and the seed both in frame: the view closes in as the gap does.
        let centre = OnboardingV3Demo.alongWalk(walker, metres: gap * 0.55)
        return OnboardingV3Pose(latitude: centre.latitude, longitude: centre.longitude,
                                distance: max(380, gap * 1.7), pitch: 58, heading: OnboardingV3Demo.walkBearing)
    }

    /// While the walk is held. The camera is sent once, to where the walk
    /// ends, over the time the rest of the walk takes; letting go stops it
    /// where the walker is. Setting it every tick (as before) cost the main
    /// thread about 60 ms a second inside MapKit.
    func walk() async {
        guard isHolding, let target = demo.target else {
            if let walker = demo.walker(), !demo.isRevealed {
                withAnimation(.easeOut(duration: 0.25)) { director.follow(walkPose(walker), kind: .street) }
            }
            return
        }
        let left = (demo.remaining - OnboardingV3Demo.revealRadius) / OnboardingV3Demo.walkSpeed
        let end = OnboardingV3Demo.alongWalk(target.coordinate, metres: -OnboardingV3Demo.revealRadius)
        withAnimation(.linear(duration: left)) {
            director.follow(walkPose(end, gap: OnboardingV3Demo.revealRadius), kind: .street)
        }
        let tick = 1.0 / 15
        while isHolding, !Task.isCancelled {
            let revealed = demo.walk(seconds: tick)
            if revealed {
                isHolding = false
                reveal()
                return
            }
            try? await Task.sleep(for: .seconds(tick))
        }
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

    /// Reduce Motion's tap and the accessibility action: the whole walk.
    func walkAtOnce() {
        isHolding = false
        guard demo.walk(seconds: OnboardingV3Demo.walkStart / OnboardingV3Demo.walkSpeed) else { return }
        if let walker = demo.walker() { director.follow(walkPose(walker), kind: .street) }
        reveal()
    }
}
