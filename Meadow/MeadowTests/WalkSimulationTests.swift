import XCTest
import CoreLocation
@testable import Meadow

/// The development walk simulator's pace, and the Explore camera's follow rules.
@MainActor
final class WalkSimulationTests: XCTestCase {

    func testLogSliderMapping() {
        check(abs(WalkPace.speed(atPosition: 0) - 1) < 1e-9, "the left end is 1 m/s")
        check(abs(WalkPace.speed(atPosition: 1) - 250) < 1e-6, "the right end is 250 m/s")
        check(abs(WalkPace.speed(atPosition: 0.5) - sqrt(250)) < 1e-6, "the middle is the geometric mean")
        for speed in [1.4, 3, 14, 40, 250] {
            check(abs(WalkPace.speed(atPosition: WalkPace.position(forSpeed: speed)) - speed) < 1e-6,
                  "position and speed round-trip at \(speed) m/s")
        }
        check(WalkPace.position(forSpeed: 0.1) == 0 && WalkPace.position(forSpeed: 999) == 1,
              "out-of-range speeds clamp to the ends")
        check(WalkPace.position(forSpeed: WalkPace.Preset.car.speed) > 0.4,
              "everyday speeds get most of the slider, not the first sliver")
    }

    func testPresets() {
        let speeds = WalkPace.Preset.allCases.map(\.speed)
        check(speeds == [1.4, 3, 6, 14, 30, 40, 250], "presets: walk, run, bike, car, highway, train, plane")
        check(speeds.allSatisfy { WalkPace.speedRange.contains($0) }, "every preset is on the slider")
        check(WalkPace(speed: 14.3, interval: 1).preset == .car, "a speed within 5% names its preset")
        check(WalkPace(speed: 20, interval: 1).preset == nil, "a speed between presets names none")
        check(WalkPace.standard.preset == .walk, "a walk is the default")
        check(abs(WalkPace(speed: 14, interval: 1).kilometresPerHour - 50.4) < 1e-9, "km/h is m/s × 3.6")
    }

    func testServerJumpLimit() {
        check(!WalkPace(speed: WalkPace.Preset.train.speed, interval: 1).isRefusedByServer, "a train is believed")
        check(!WalkPace(speed: 100, interval: 1).isRefusedByServer, "exactly 100 m/s is still believed")
        check(WalkPace(speed: WalkPace.Preset.plane.speed, interval: 1).isRefusedByServer, "a plane is refused")
    }

    func testStepDistancePerFix() {
        check(WalkPace(speed: 14, interval: 2).stepMeters == 28, "a fix moves speed × interval")
        let start = CLLocationCoordinate2D(latitude: 43.65, longitude: -79.38)
        let target = MockFixtures.offset(start, east: 1000, north: 0)
        let step = WalkPace.advance(from: start, toward: target, meters: 28)
        let moved = CLLocation(latitude: start.latitude, longitude: start.longitude)
            .distance(from: CLLocation(latitude: step.coordinate.latitude, longitude: step.coordinate.longitude))
        check(abs(moved - 28) < 0.5 && !step.arrived, "a step covers its distance toward the waypoint")
        let last = WalkPace.advance(from: start, toward: target, meters: 5000)
        check(last.arrived && last.coordinate.latitude == target.latitude && abs(last.moved - 1000) < 5,
              "a step longer than the way left lands on the waypoint, not past it")
        check(WalkPace(speed: 250, interval: 5).waypointDistance(random: 0) == 12_500,
              "a fast walk heads at least ten fixes away")
        check(WalkPace.standard.waypointDistance(random: 0.5) == 350, "a walk wanders a few hundred metres")
    }

    func testFollowStateMachine() {
        var follow = MapFollow()
        check(follow.isFollowing && follow.followsFix, "the map starts on you")

        follow.touchMoved(distance: 0)
        check(follow.isFollowing && !follow.followsFix, "a finger down holds fixes but keeps following")
        follow.touchEnded()
        check(follow.followsFix, "a tap leaves following on")

        follow.touchMoved(distance: 3)
        follow.touchMoved(distance: MapFollow.panThreshold)
        check(!follow.isFollowing, "a pan turns following off at once")
        follow.touchEnded()
        check(!follow.followsFix, "fixes after a pan do not turn following back on")

        follow.locate()
        check(follow.isFollowing && follow.followsFix, "the locate button turns following on")
        follow.stop()
        check(!follow.isFollowing, "framing a seed stops following")
    }

    func testLocateKeepsTheSimulatedWalk() {
        let location = LocationService()
        location.startSimulation()
        defer { location.stopSimulation() }
        var follow = MapFollow()
        follow.touchMoved(distance: 40)
        follow.locate()
        check(location.isSimulating, "following again does not stop the walk")
        check(location.currentCoordinate != nil
              && location.currentCoordinate?.latitude == MockFixtures.torontoAnchor.latitude,
              "the position to follow is the simulated one")

        location.walkPace = WalkPace(speed: 40, interval: 0.5)
        check(location.isSimulating && location.walkPace.stepMeters == 20, "pace changes apply mid-walk")
    }
}
