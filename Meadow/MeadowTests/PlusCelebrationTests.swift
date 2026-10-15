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
}
