import XCTest
import SwiftUI
@testable import Meadow

/// The rustle (Figma `Meadow/Map Engagement` · 04–06): cadence, pause rules,
/// placement and the board's keyframes.
final class RustleTests: XCTestCase {

    func testCadenceStaysInsideTheOwnersWindow() {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<200 {
            check(Rustle.interval.contains(Rustle.nextDelay(using: &generator)), "6–10 s")
        }
    }

    func testPauseRules() {
        XCTAssertTrue(Rustle.mayStart(cameraSettled: true, covered: false, lowPower: false, scenePhase: .active))
        XCTAssertFalse(Rustle.mayStart(cameraSettled: false, covered: false, lowPower: false, scenePhase: .active), "panning")
        XCTAssertFalse(Rustle.mayStart(cameraSettled: true, covered: true, lowPower: false, scenePhase: .active), "sheet")
        XCTAssertFalse(Rustle.mayStart(cameraSettled: true, covered: false, lowPower: true, scenePhase: .active), "Low Power")
        XCTAssertFalse(Rustle.mayStart(cameraSettled: true, covered: false, lowPower: false, scenePhase: .background))
        XCTAssertFalse(Rustle.mayStart(cameraSettled: true, covered: false, lowPower: false, scenePhase: .inactive))
    }

    func testTuftsTakeTurns() {
        XCTAssertEqual(Rustle.nextTurn(after: 0, tuftCount: 3), 1)
        XCTAssertEqual(Rustle.nextTurn(after: 2, tuftCount: 3), 0)
        XCTAssertEqual(Rustle.nextTurn(after: 0, tuftCount: 1), 0)
        XCTAssertEqual(Rustle.nextTurn(after: 4, tuftCount: 0), 0)
    }

    func testCycleHasOneLeaderAndNeverMovesAsOneBlock() {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<200 {
            let plan = Rustle.cycle(leader: 1, tuftCount: 3, zoom: .street, using: &generator)
            XCTAssertEqual(plan[1], Rustle.Gust(delay: 0, amplitude: 1, leaves: 3), "the leader plays in full")
            for (index, gust) in plan where index != 1 {
                check((0.6...1.2).contains(gust.delay), "followers start 0.6–1.2 s later")
                check((0.6...0.8).contains(gust.amplitude), "and sway less")
                check(gust.leaves <= 1, "with at most one leaf")
            }
        }
        XCTAssertEqual(Rustle.cycle(leader: 0, tuftCount: 1, zoom: .far, using: &generator).count, 1)
    }

    func testZoomLadder() {
        XCTAssertEqual(Rustle.Zoom(spanMeters: 600), .street)
        XCTAssertEqual(Rustle.Zoom(spanMeters: 2_000), .neighbourhood)
        XCTAssertEqual(Rustle.Zoom(spanMeters: 8_000), .far)
        XCTAssertEqual(Rustle.Zoom.street.tuftWidth, 44)
        XCTAssertEqual(Rustle.Zoom.street.tuftCount, 3)
        XCTAssertEqual(Rustle.Zoom.far.tuftCount, 1)
        XCTAssertEqual(Rustle.Zoom.far.leafCount, 0)
    }

    func testTuftsLandInsideTheArea() {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<500 {
            let point = Rustle.randomPoint(using: &generator)
            check(hypot(point.x, point.y) <= 1, "inside the unit disc")
        }
    }

    func testSwayFollowsTheBoardsKeys() {
        XCTAssertEqual(Rustle.bladeAngle(at: 0.1, amplitude: 1, delay: 0), 0, "still during the pre-roll")
        XCTAssertEqual(Rustle.bladeAngle(at: 0.38, amplitude: 1, delay: 0), 5, accuracy: 0.001)
        XCTAssertEqual(Rustle.bladeAngle(at: 0.72, amplitude: 1, delay: 0), -20, accuracy: 0.001)
        XCTAssertEqual(Rustle.bladeAngle(at: 0.72, amplitude: 1.12, delay: 0), -22.4, accuracy: 0.001)
        XCTAssertEqual(Rustle.bladeAngle(at: 0.76, amplitude: 1, delay: 0.04), -20, accuracy: 0.001, "lagging layers peak late")
        XCTAssertEqual(Rustle.bladeAngle(at: 2.6, amplitude: 1, delay: 0), 0, "back at rest")
    }

    func testLeavesFlyAndComeBackOnlyAfterFading() {
        let a = Rustle.leafFlights[0]
        XCTAssertEqual(Rustle.leafPose(a, at: 0), Rustle.LeafPose())
        let top = Rustle.leafPose(a, at: a.start + 1.68)
        XCTAssertEqual(top.offset.height, -48, accuracy: 0.001)
        XCTAssertEqual(top.opacity, 0, accuracy: 0.001)
        XCTAssertEqual(Rustle.leafPose(a, at: 2.6).opacity, 0, accuracy: 0.001, "not re-attached while visible")
        XCTAssertEqual(Rustle.leafPose(a, at: 2.9).opacity, 1, accuracy: 0.001)
        XCTAssertEqual(Rustle.leafPose(Rustle.leafFlights[2], at: 0).opacity, 0, "leaf C hides at rest")
    }

    func testReduceMotionIsACrossFade() {
        XCTAssertEqual(Rustle.reducedMix(at: 0), 0)
        XCTAssertEqual(Rustle.reducedMix(at: 0.3), 1, accuracy: 0.001)
        XCTAssertEqual(Rustle.reducedMix(at: 0.6), 0)
    }
}
