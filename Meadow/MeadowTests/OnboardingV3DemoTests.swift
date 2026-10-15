import XCTest
@testable import Meadow

/// Onboarding v3's demo world, beats 2 to 5: the walk, reveal, collect, song.
@MainActor
final class OnboardingV3DemoTests: XCTestCase {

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
        XCTAssertEqual(director.position.camera?.centerCoordinate.longitude ?? 0,
                       OnboardingV3Shot.globe.pose.longitude, accuracy: 0.1)
        director.go(to: .street, reduceMotion: false)
        XCTAssertEqual(director.flight?.style, .fly)
    }
}
