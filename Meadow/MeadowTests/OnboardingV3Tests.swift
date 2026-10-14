import XCTest
import CoreLocation
@testable import Meadow

/// Onboarding v3's step machine and camera director (plan of 2026-10-14).
@MainActor
final class OnboardingV3Tests: XCTestCase {

    // MARK: - Step machine

    func testTourWalksAllNineBeatsInOrder() {
        var machine = OnboardingV3Machine()
        machine.start(.tour)
        var seen = [OnboardingV3Step.welcome, machine.step]
        while machine.step != .land { machine.advance(); seen.append(machine.step) }
        XCTAssertEqual(seen, OnboardingV3Step.allCases)
        XCTAssertFalse(machine.hasAccount)
        machine.advance()
        XCTAssertEqual(machine.step, .land, "the last beat has nothing after it")
    }

    func testAppleEntersAtTheFlyInWithTheAccountMade() {
        var machine = OnboardingV3Machine()
        machine.start(.apple)
        XCTAssertEqual(machine.step, .flyIn)
        XCTAssertTrue(machine.hasAccount)
        machine.start(.tour)
        XCTAssertEqual(machine.step, .flyIn, "start only works from the welcome")
        XCTAssertTrue(machine.hasAccount)
    }

    func testBackOnlyOnBeatsThreeToEight() {
        XCTAssertEqual(OnboardingV3Step.allCases.filter(\.allowsBack).map(\.rawValue), Array(3...8))
        var machine = OnboardingV3Machine()
        machine.start(.tour)
        machine.back()
        XCTAssertEqual(machine.step, .flyIn)
        machine.advance(); machine.advance()
        machine.back()
        XCTAssertEqual(machine.step, .walk)
        XCTAssertEqual(machine.direction, .back)
        machine.advance()
        XCTAssertEqual(machine.direction, .forward)
    }

    func testSkipLeavesTheDemoForTheSongBeat() {
        XCTAssertEqual(OnboardingV3Step.allCases.filter(\.showsSkip).map(\.rawValue), Array(2...4))
        var machine = OnboardingV3Machine()
        machine.skip()
        XCTAssertEqual(machine.step, .welcome)
        machine.start(.tour)
        machine.skip()
        XCTAssertEqual(machine.step, .song)
        machine.skip()
        XCTAssertEqual(machine.step, .song)
    }

    func testProgressGrowsFromZeroToOne() {
        let values = OnboardingV3Step.allCases.map(\.progress)
        XCTAssertEqual(values.first, 0)
        XCTAssertEqual(values.last, 1)
        XCTAssertEqual(values, values.sorted())
    }

    func testCameraShotsPerBeat() {
        XCTAssertEqual(OnboardingV3Step.welcome.shot, .globe)
        let street: [OnboardingV3Step] = [.flyIn, .walk, .collect, .song]
        let user: [OnboardingV3Step] = [.plant, .account, .notifications, .land]
        XCTAssertTrue(street.allSatisfy { $0.shot == .street })
        XCTAssertTrue(user.allSatisfy { $0.shot == .user })
    }

    // MARK: - Flights

    func testGlobeToStreetDivesOverTheCity() {
        let flight = OnboardingV3Flight.plan(from: OnboardingV3Shot.globe.pose, to: .street, reduceMotion: false)
        XCTAssertEqual(flight.style, .fly)
        XCTAssertEqual(flight.waypoints, [OnboardingV3Shot.city.pose])
        XCTAssertEqual(flight.end, OnboardingV3Shot.street.pose)
        XCTAssertEqual(flight.duration, 3.0)
    }

    func testFarStreetsClimbAndNearStreetsFlyStraight() {
        let far = OnboardingV3Shot.user(.init(latitude: 45.50, longitude: -73.57)) // Montreal
        let climb = OnboardingV3Flight.plan(from: OnboardingV3Shot.street.pose, to: far, reduceMotion: false)
        XCTAssertEqual(climb.waypoints.count, 1)
        XCTAssertGreaterThan(climb.waypoints[0].distance, 100_000)

        let near = OnboardingV3Shot.user(.init(latitude: 43.6465, longitude: -79.4637))
        let hop = OnboardingV3Flight.plan(from: OnboardingV3Shot.street.pose, to: near, reduceMotion: false)
        XCTAssertTrue(hop.waypoints.isEmpty)
        XCTAssertEqual(hop.style, .fly)
    }

    func testReduceMotionCrossFades() {
        let flight = OnboardingV3Flight.plan(from: OnboardingV3Shot.globe.pose, to: .street, reduceMotion: true)
        XCTAssertEqual(flight.style, .crossfade)
        XCTAssertTrue(flight.waypoints.isEmpty)
    }

    func testSamplesEaseAndZoomInLogSpace() {
        let start = OnboardingV3Shot.globe.pose
        let flight = OnboardingV3Flight.plan(from: start, to: .street, reduceMotion: false)
        let samples = flight.samples(from: start, count: 30)
        XCTAssertEqual(samples.count, 30)
        XCTAssertEqual(samples.last?.distance ?? 0, flight.end.distance, accuracy: 0.01)
        XCTAssertEqual(samples.last?.latitude ?? 0, flight.end.latitude, accuracy: 1e-9)
        let distances = samples.map(\.distance)
        XCTAssertEqual(distances, distances.sorted(by: >), "a dive only ever descends")
        // Halfway through the time the camera is at the city, not still in orbit.
        XCTAssertEqual(samples[14].distance, OnboardingV3Shot.city.pose.distance, accuracy: 30_000)
    }

    func testHeadingTurnsTheShortWay() {
        var start = OnboardingV3Shot.street.pose
        start.heading = 350
        var end = start
        end.heading = 10
        XCTAssertEqual(OnboardingV3Flight.mix(start, end, 0.5).heading, 360, accuracy: 0.001)
    }

    // MARK: - Director

    func testDirectorFliesOncePerNewShot() {
        let director = OnboardingV3CameraDirector()
        XCTAssertEqual(director.shot.kind, .globe)
        director.go(to: .street, reduceMotion: false)
        XCTAssertEqual(director.flightID, 1)
        XCTAssertEqual(director.shot, .street)
        XCTAssertEqual(director.flight?.waypoints.count, 1)
        director.go(to: .street, reduceMotion: false)
        XCTAssertEqual(director.flightID, 1, "the shot already held does not fly")
    }

    func testUserShotFallsBackToTheStreetUntilLocated() {
        let director = OnboardingV3CameraDirector()
        director.go(to: .street, reduceMotion: false)
        director.go(to: .user, reduceMotion: false)
        XCTAssertEqual(director.flightID, 1, "no location yet: the street stands in")
        director.userCoordinate = .init(latitude: 43.6465, longitude: -79.4637)
        director.go(to: .user, reduceMotion: false)
        XCTAssertEqual(director.flightID, 2)
        XCTAssertEqual(director.shot.kind, .user)
    }

    func testInterruptedFlightLandsOnlyTheLatest() {
        let director = OnboardingV3CameraDirector()
        director.userCoordinate = .init(latitude: 43.6465, longitude: -79.4637)
        director.go(to: .street, reduceMotion: false)
        director.go(to: .user, reduceMotion: false)
        director.land(1)
        XCTAssertEqual(director.position.camera?.distance, OnboardingV3Shot.globe.pose.distance,
                       "a stale flight does not move the resting camera")
        director.land(2)
        XCTAssertEqual(director.position.camera?.distance, 600)
    }

    func testReduceMotionVeilsThenCuts() async throws {
        let director = OnboardingV3CameraDirector()
        director.go(to: .street, reduceMotion: true)
        XCTAssertTrue(director.isVeiled)
        try await Task.sleep(for: .seconds(OnboardingV3Flight.crossfadeDuration))
        XCTAssertFalse(director.isVeiled)
        XCTAssertEqual(director.position.camera?.distance, OnboardingV3Shot.street.pose.distance)
    }

    // MARK: - Demo world (beats 2 to 5)

    func testWalkNeedsATargetAndCountsDown() {
        var demo = OnboardingV3Demo()
        XCTAssertFalse(demo.walk(seconds: 1), "nothing targeted, nothing to walk to")
        XCTAssertEqual(demo.remaining, OnboardingV3Demo.walkStart)
        demo.targetNearest()
        XCTAssertEqual(demo.targetID, demo.seeds.first?.id)
        demo.walk(seconds: 1)
        XCTAssertEqual(demo.remaining, 500 - OnboardingV3Demo.walkSpeed, accuracy: 0.001)
        XCTAssertEqual(demo.walkProgress, OnboardingV3Demo.walkSpeed / 450, accuracy: 0.001)
        XCTAssertNotNil(demo.walker(), "a target gives the walker a place")
    }

    func testTargetHoldsOnceWalkingBegins() {
        var demo = OnboardingV3Demo()
        let first = demo.seeds[0].id, second = demo.seeds[1].id
        demo.target(second)
        XCTAssertEqual(demo.targetID, second)
        demo.walk(seconds: 0.5)
        demo.target(first)
        XCTAssertEqual(demo.targetID, second)
        demo.target(UUID())
        XCTAssertEqual(demo.targetID, second)
    }

    func testRevealFiresOnceAtFiftyMetres() {
        var demo = OnboardingV3Demo()
        demo.targetNearest()
        var reveals = 0
        for _ in 0..<200 where demo.walk(seconds: 1.0 / 15) { reveals += 1 }
        XCTAssertEqual(reveals, 1)
        XCTAssertTrue(demo.isRevealed)
        XCTAssertEqual(demo.remaining, OnboardingV3Demo.revealRadius)
        XCTAssertEqual(demo.walkProgress, 1, accuracy: 0.001)
        // Just outside the radius it is still a mystery.
        var near = OnboardingV3Demo()
        near.targetNearest()
        near.walk(seconds: (500 - 51) / OnboardingV3Demo.walkSpeed)
        XCTAssertFalse(near.isRevealed)
    }

    func testCollectOnlyAfterTheReveal() {
        var demo = OnboardingV3Demo()
        demo.targetNearest()
        XCTAssertFalse(demo.collect())
        demo.walk(seconds: 10)
        XCTAssertTrue(demo.collect())
        XCTAssertTrue(demo.isCollected)
        XCTAssertFalse(demo.collect(), "collected once")
    }

    func testSongSelectionIsKeptAndReplaceable() {
        var demo = OnboardingV3Demo()
        XCTAssertNil(demo.chosenTrack)
        let first = demo.seeds[0].track, second = demo.seeds[1].track
        demo.choose(first)
        XCTAssertEqual(demo.chosenTrack, first)
        demo.choose(second)
        XCTAssertEqual(demo.chosenTrack, second)
        demo.choose(nil)
        XCTAssertNil(demo.chosenTrack, "Choose later leaves the seed empty")
    }

    func testDemoSongReplacesTheFirstSeedsTrack() {
        var demo = OnboardingV3Demo()
        let song = demo.seeds[2].track
        demo.useTrack(song)
        XCTAssertEqual(demo.seeds[0].track, song)
        XCTAssertEqual(demo.seeds.count, 4)
    }

    func testDriftNeverLandsAndAMoveStartsFromIt() {
        let director = OnboardingV3CameraDirector()
        director.drift()
        XCTAssertEqual(director.flight?.style, .drift)
        director.land(director.flightID)
        XCTAssertEqual(director.position.camera?.centerCoordinate.longitude, OnboardingV3Shot.globe.pose.longitude)
        director.go(to: .street, reduceMotion: false)
        XCTAssertEqual(director.flight?.style, .fly)
    }
}
