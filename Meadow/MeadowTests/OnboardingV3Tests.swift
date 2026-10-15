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

    func testBackReturnsToTheBeatItCameFrom() {
        var machine = OnboardingV3Machine()
        machine.start(.tour)
        machine.skip()
        XCTAssertEqual(machine.step, .song)
        machine.back()
        XCTAssertEqual(machine.step, .flyIn, "after Skip, Back is the beat that was skipped from")
        machine.advance(); machine.advance(); machine.advance(); machine.advance()
        XCTAssertEqual(machine.step, .plant)
        machine.back(); machine.back()
        XCTAssertEqual(machine.step, .collect)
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
}
