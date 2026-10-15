import CoreLocation
import SwiftUI

/// Beats 2 to 4 of `OnboardingV3Flow`: the mysteries, the walk and the collect.
extension OnboardingV3Flow {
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
        // Looking up the street from behind the walker, with the walker and
        // the seed both in frame: the view closes in as the gap does.
        let gap = demo.remaining
        let centre = MockFixtures.offset(walker, east: 0, north: gap * 0.55)
        return OnboardingV3Pose(latitude: centre.latitude, longitude: centre.longitude,
                                distance: max(380, gap * 1.7), pitch: 58, heading: 0)
    }

    /// While the walk is held: 15 steps a second, the camera gliding along.
    func walk() async {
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

    func reveal() {
        guard let target = demo.target else { return }
        play(MarkerBeat(kind: .reveal, isReduced: reduceMotion, leadsWave: true), on: target.id)
        model.player.play(target.track, from: target)
    }

    func collect() {
        guard let id = demo.targetID, demo.collect() else { return }
        play(MarkerBeat(kind: .collected, isReduced: reduceMotion), on: id)
    }
}
