import XCTest
@testable import Meadow

/// Meadow+ · 04 Bloom: the beats, the skip rule and play-once.
final class PlusCelebrationTests: XCTestCase {

    func testTapsSkipOnlyAfter400msAndBeforeTheEnd() {
        XCTAssertNil(PlusCelebration.skip(at: 0.2))
        XCTAssertEqual(PlusCelebration.skip(at: 0.4), PlusCelebration.duration)
        XCTAssertNil(PlusCelebration.skip(at: PlusCelebration.duration))
    }

    func testBadgeRisesSweepsOnceThenLandsOnAvatarThenNameRow() {
        let start = PlusCelebration.badge(at: 0)
        XCTAssertEqual(start.rise, 0)
        XCTAssertNil(start.sweep)
        XCTAssertNotNil(PlusCelebration.badge(at: 0.85).sweep)
        XCTAssertNil(PlusCelebration.badge(at: 1.2).sweep, "one sweep only")
        let onAvatar = PlusCelebration.badge(at: PlusCelebration.landAvatar)
        XCTAssertEqual(onAvatar.flight, 1, accuracy: 1e-9)
        XCTAssertEqual(onAvatar.nameBadge, 0, accuracy: 1e-9, "the name row follows the avatar")
        let end = PlusCelebration.badge(at: PlusCelebration.duration)
        XCTAssertEqual(end.rise, 1, accuracy: 1e-9)
        XCTAssertEqual(end.nameBadge, 1, accuracy: 1e-9)
    }

    func testEveryRowHasGrownByTheEnd() {
        for row in 0..<4 {
            XCTAssertEqual(PlusCelebration.growth(row: row, of: 4, at: 0), 0, accuracy: 1e-9)
            XCTAssertEqual(PlusCelebration.growth(row: row, of: 4, at: PlusCelebration.growEnd), 1, accuracy: 1e-9)
        }
    }

    func testPlaysOncePerAppleIDAndVariant() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PlusCelebrationTests"))
        defaults.removePersistentDomain(forName: "PlusCelebrationTests")
        let ledger = PlusCelebrationLedger(defaults: defaults)
        XCTAssertTrue(ledger.shouldPlay(.member, appleID: "a"))
        ledger.markPlayed(.member, appleID: "a")
        XCTAssertFalse(ledger.shouldPlay(.member, appleID: "a"))
        XCTAssertTrue(ledger.shouldPlay(.member, appleID: "b"))
        XCTAssertTrue(ledger.shouldPlay(.founding, appleID: "a"))
    }

    func testTuftsAreSeededAndVaried() {
        XCTAssertEqual(PlusCelebration.tuft(row: 2, column: 5, blades: 10),
                       PlusCelebration.tuft(row: 2, column: 5, blades: 10), "same meadow every frame")
        let row = (0..<12).map { PlusCelebration.tuft(row: 3, column: $0, blades: 10) }
        XCTAssertGreaterThan(Set(row.map(\.mirrored)).count, 1)
        XCTAssertGreaterThan(Set(row.map(\.omittedBlade)).count, 3)
        for tuft in row {
            XCTAssert((0.78...1.22).contains(tuft.scale))
            XCTAssert((-7...7).contains(tuft.rotation))
            XCTAssert((-0.35...0.35).contains(tuft.jitter))
        }
    }

    func testFlightStartsAndEndsOnItsPointsAndBowsOut() {
        let start = CGPoint(x: 0, y: 450), bow = CGPoint(x: 180, y: 330), end = CGPoint(x: 34, y: 260)
        XCTAssertEqual(PlusCelebration.flightPoint(from: start, bow: bow, to: end, 0), start)
        XCTAssertEqual(PlusCelebration.flightPoint(from: start, bow: bow, to: end, 1), end)
        XCTAssertGreaterThan(PlusCelebration.flightPoint(from: start, bow: bow, to: end, 0.75).x, 80,
                             "clear of the name row's right edge as it passes its height")
    }
}
