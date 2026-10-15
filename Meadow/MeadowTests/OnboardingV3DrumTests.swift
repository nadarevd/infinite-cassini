import XCTest
import SwiftUI
@testable import Meadow

/// The welcome's city drum (Figma spec 569:2006): order, timing, pause,
/// landing on the guest's city, and the Reduce Motion and accessibility
/// fallbacks.
final class OnboardingV3DrumTests: XCTestCase {

    func testCitiesStartWithTheOwnersOrderAndNeverRepeat() {
        let cities = OnboardingV3Drum.cities
        XCTAssertEqual(Array(cities.prefix(6)), ["Toronto", "New York", "Chicago", "Cupertino", "London", "Tokyo"])
        XCTAssertEqual(Set(cities).count, cities.count, "no city twice")
        XCTAssertEqual(cities.count, 22)
    }

    func testHoldsThenRollsAndLoopsBackToToronto() {
        var drum = OnboardingV3Drum(style: .roll, now: 0)
        XCTAssertEqual(drum.city, "Toronto")
        XCTAssertEqual(drum.nextChange ?? 0, 1.9, accuracy: 0.02)
        XCTAssertTrue(drum.isHolding)
        drum.tick(1.8)
        XCTAssertEqual(drum.city, "Toronto", "still holding")
        drum.tick(1.9)
        XCTAssertEqual(drum.city, "New York")
        XCTAssertEqual(drum.previous, "Toronto")
        XCTAssertEqual(drum.nextChange ?? 0, 2.5, accuracy: 0.02)
        XCTAssertTrue(drum.isChanging)
        XCTAssertEqual(drum.changes, 1)
        drum.tick(2.51)
        XCTAssertEqual(drum.nextChange ?? 0, 4.4, accuracy: 0.02, "2.5 s a city")
        XCTAssertTrue(drum.isHolding)

        var seen = [drum.city]
        var now = 2.5
        while seen.count < OnboardingV3Drum.cities.count + 1, let next = drum.nextChange {
            now = next
            drum.tick(now)
            if case .changing = drum.phase { seen.append(drum.city) }
        }
        XCTAssertEqual(Array(seen.prefix(OnboardingV3Drum.cities.count)),
                       Array(OnboardingV3Drum.cities.dropFirst()) + ["Toronto"])
    }

    func testPauseFreezesAndResumeHoldsWithoutCatchingUp() {
        var drum = OnboardingV3Drum(style: .roll, now: 0)
        drum.tick(1.9)
        drum.pause()
        XCTAssertEqual(drum.city, "New York", "the roll under way completes")
        drum.tick(100)
        XCTAssertEqual(drum.city, "New York", "nothing moves while paused")
        drum.resume(100)
        XCTAssertEqual(drum.nextChange ?? 0, 101.9, accuracy: 0.02, "a full hold on the same city")
        XCTAssertTrue(drum.isHolding)
        drum.tick(101.91)
        XCTAssertEqual(drum.city, "Chicago", "one roll, not the forty missed")
    }

    func testLandsOnTheGuestsCityAfterTheCurrentRollThenStops() {
        var drum = OnboardingV3Drum(style: .roll, now: 0)
        drum.tick(1.9)
        drum.land(on: "Halifax", now: 2.0)
        XCTAssertEqual(drum.city, "New York", "the current roll finishes first")
        drum.tick(2.51)
        XCTAssertEqual(drum.city, "Halifax")
        XCTAssertEqual(drum.changeDuration, 0.8, "one slower roll")
        XCTAssertEqual(drum.nextChange ?? 0, 3.3, accuracy: 0.02)
        XCTAssertTrue(drum.isChanging)
        drum.tick(3.33)
        XCTAssertEqual(drum.phase, .stopped)
        XCTAssertNil(drum.nextChange)
        drum.land(on: "Paris", now: 4)
        XCTAssertEqual(drum.city, "Halifax", "it lands once")
    }

    func testLandingWhileHoldingRollsAtOnceAndOnTheSameCityJustStops() {
        var drum = OnboardingV3Drum(style: .roll, now: 0)
        drum.land(on: "Lisbon", now: 1)
        XCTAssertEqual(drum.city, "Lisbon")
        XCTAssertEqual(drum.nextChange ?? 0, 1.8, accuracy: 0.02)
        XCTAssertTrue(drum.isChanging)

        var home = OnboardingV3Drum(style: .roll, now: 0)
        home.land(on: "Toronto", now: 1)
        XCTAssertEqual(home.phase, .stopped)
        XCTAssertEqual(home.changes, 0)
    }

    func testReduceMotionCrossFadesAndHoldsLonger() {
        var drum = OnboardingV3Drum(style: .fade, now: 0)
        XCTAssertEqual(drum.nextChange ?? 0, 3, accuracy: 0.02)
        XCTAssertTrue(drum.isHolding)
        drum.tick(3)
        XCTAssertEqual(drum.nextChange ?? 0, 3.35, accuracy: 0.02)
        XCTAssertTrue(drum.isChanging)
    }

    func testStillStyleNeverChanges() {
        var drum = OnboardingV3Drum(style: .still, now: 0)
        XCTAssertNil(drum.nextChange)
        drum.tick(1_000)
        drum.land(on: "Oslo", now: 1_000)
        XCTAssertEqual(drum.city, "Toronto")
        XCTAssertEqual(drum.changes, 0)
    }

    func testAccessibilityChoosesTheStyle() {
        func style(_ reduce: Bool, _ voiceOver: Bool, _ size: DynamicTypeSize) -> OnboardingV3Drum.Style {
            OnboardingV3DrumLine.style(reduceMotion: reduce, voiceOver: voiceOver, typeSize: size)
        }
        XCTAssertEqual(style(false, false, .large), .roll)
        XCTAssertEqual(style(true, false, .large), .fade)
        XCTAssertEqual(style(false, true, .large), .still, "VoiceOver hears one static line")
        XCTAssertEqual(style(false, false, .accessibility1), .still, "the largest sizes stop the drum")
        XCTAssertEqual(style(false, false, .xxxLarge), .roll)
    }
}

private extension OnboardingV3Drum {
    var isHolding: Bool { if case .holding = phase { true } else { false } }
    var isChanging: Bool { if case .changing = phase { true } else { false } }
}
