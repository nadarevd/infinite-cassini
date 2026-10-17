import XCTest
@testable import Meadow

/// Location check refusals (audit 2026-10-15): 517 MW429 in 72 h from
/// walking. The app now spends under `meadow_check_position`'s 30 a minute.
final class PositionBudgetTests: XCTestCase {

    private let start = Date(timeIntervalSince1970: 1_000_000)

    func testEveryLocationCheckedRPCSpendsTheBudget() {
        XCTAssertEqual(PositionBudget.Use(path: "rpc/nearest_seed"), .hint)
        XCTAssertEqual(PositionBudget.Use(path: "rpc/seed_areas"), .hint)
        XCTAssertEqual(PositionBudget.Use(path: "rpc/nearby_seeds_v3"), .map)
        XCTAssertEqual(PositionBudget.Use(path: "rpc/reveal_seed"), .map)
        XCTAssertEqual(PositionBudget.Use(path: "rpc/collect_seed"), .user)
        XCTAssertNil(PositionBudget.Use(path: "rpc/plant_seed"))
    }

    func testEveryCeilingIsUnderTheServers() {
        for use in [PositionBudget.Use.hint, .map, .user] {
            XCTAssertLessThan(use.ceiling.minute, 30)
            XCTAssertLessThan(use.ceiling.hour, 600)
        }
    }

    func testDecorationStopsFirstAndACollectStillGoesThrough() {
        var budget = PositionBudget()
        var hints = 0
        while budget.take(.hint, now: start) { hints += 1 }
        XCTAssertEqual(hints, PositionBudget.Use.hint.ceiling.minute)
        XCTAssertTrue(budget.take(.map, now: start), "the map keeps going after the hints stop")
        var total = hints + 1
        while budget.take(.map, now: start) { total += 1 }
        XCTAssertEqual(total, PositionBudget.Use.map.ceiling.minute)
        XCTAssertTrue(budget.take(.user, now: start), "a collect has the last of the minute")
    }

    func testTheMinuteRollsOver() {
        var budget = PositionBudget()
        while budget.take(.map, now: start) {}
        XCTAssertFalse(budget.take(.map, now: start.addingTimeInterval(59)))
        XCTAssertTrue(budget.take(.map, now: start.addingTimeInterval(61)))
    }

    func testTheHourCapsAWalkThatNeverStops() {
        var budget = PositionBudget()
        let times = stride(from: 0, to: 3600, by: 2).map { start.addingTimeInterval(Double($0)) }
        let calls = times.filter { budget.take(.map, now: $0) }.count
        XCTAssertEqual(calls, PositionBudget.Use.map.ceiling.hour)
    }

    func testARefusalPausesEverythingAndRepeatedOnesWaitLonger() {
        var budget = PositionBudget()
        budget.refused(code: "MW429", now: start)
        XCTAssertFalse(budget.take(.user, now: start.addingTimeInterval(59)))
        XCTAssertTrue(budget.take(.user, now: start.addingTimeInterval(60)))
        budget.refused(code: "MW429", now: start.addingTimeInterval(60))
        XCTAssertFalse(budget.take(.user, now: start.addingTimeInterval(60 + 119)))
        XCTAssertTrue(budget.take(.user, now: start.addingTimeInterval(60 + 120)))
        budget.answered()
        budget.refused(code: "MW429", now: start.addingTimeInterval(200))
        XCTAssertTrue(budget.take(.user, now: start.addingTimeInterval(260)), "an answer starts the pauses over")
    }

    func testALocationJumpPausesBriefly() {
        var budget = PositionBudget()
        budget.refused(code: "MW430", now: start)
        XCTAssertFalse(budget.take(.map, now: start.addingTimeInterval(10)))
        XCTAssertTrue(budget.take(.map, now: start.addingTimeInterval(PositionBudget.jumpPause)))
    }

    func testOnlyPaceRefusalsAreQuiet() {
        XCTAssertTrue(PositionBudget.isPaceRefusal(PositionBudget.refusal))
        XCTAssertTrue(PositionBudget.isPaceRefusal(BackendError.constraint(code: "MW430", message: "")))
        XCTAssertFalse(PositionBudget.isPaceRefusal(BackendError.constraint(code: "MW001", message: "")))
        XCTAssertFalse(PositionBudget.isPaceRefusal(BackendError.network("offline")))
    }

    func testFixesArriveOneAtATimeAndOnlyTheNewestWaits() {
        var fixes = FixCoalescer<Int>()
        XCTAssertTrue(fixes.arrive(1))
        XCTAssertFalse(fixes.arrive(2))
        XCTAssertFalse(fixes.arrive(3))
        XCTAssertEqual(fixes.finished(), 3, "the fix that waited longest is stale")
        XCTAssertNil(fixes.finished())
        XCTAssertTrue(fixes.arrive(4), "idle again")
    }
}
