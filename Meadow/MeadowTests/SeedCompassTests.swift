import XCTest
import CoreLocation
@testable import Meadow

/// The seed compass (Figma `Meadow/Map Engagement` · 03): needle maths,
/// which state it shows, and what it says.
final class SeedCompassTests: XCTestCase {

    func testNeedleIsBearingMinusHeading() {
        XCTAssertEqual(SeedCompass.needleAngle(bearing: 45, heading: 0), 45)
        XCTAssertEqual(SeedCompass.needleAngle(bearing: 45, heading: 90), 315, "map turned east: the seed is up-left")
        XCTAssertEqual(SeedCompass.needleAngle(bearing: 0, heading: 360), 0)
        XCTAssertEqual(SeedCompass.needleAngle(bearing: 270, heading: -90), 0)
    }

    func testRotationTakesTheShortWay() {
        XCTAssertEqual(SeedCompass.unwrapped(0, from: 315), 360, "315 → 0 turns +45")
        XCTAssertEqual(SeedCompass.unwrapped(315, from: 0), -45)
        XCTAssertEqual(SeedCompass.unwrapped(90, from: 720), 810, "keeps the unwrapped turn count")
        XCTAssertEqual(SeedCompass.unwrapped(180, from: 0), 180)
    }

    // MARK: - Smooth needle (owner feedback: jumps and stalls on device)

    func testApproachMovesPartWayTheShortWay() {
        let next = SeedCompass.approach(350, toward: 10, elapsed: 1.0 / 60)
        XCTAssertGreaterThan(next, 350, "350 → 10 goes up through 360, not down")
        XCTAssertLessThan(next, 370)
        let back = SeedCompass.approach(10, toward: 350, elapsed: 1.0 / 60)
        XCTAssertLessThan(back, 10)
        XCTAssertGreaterThan(back, -10)
    }

    func testApproachConvergesAcrossNorthWithoutJumps() {
        var angle = 300.0
        var previous = angle
        for _ in 0 ..< 120 {
            angle = SeedCompass.approach(angle, toward: 40, elapsed: 1.0 / 60)
            XCTAssertGreaterThanOrEqual(angle, previous, "monotonic toward 400 (= 40 unwrapped)")
            XCTAssertLessThan(angle - previous, 30, "no single-frame jump")
            previous = angle
        }
        XCTAssertEqual(angle, 400, accuracy: 0.001, "lands exactly, unwrapped")
        XCTAssertTrue(SeedCompass.isSettled(angle, at: 40))
    }

    func testApproachFollowsAMovingTargetWithoutStalling() {
        // The map turning steadily at 90°/s through north, the bearing fixed.
        var angle = SeedCompass.needleAngle(bearing: 30, heading: 0)
        for frame in 1 ... 240 {
            let heading = Double(frame) * 1.5
            let target = SeedCompass.needleAngle(bearing: 30, heading: heading)
            let next = SeedCompass.approach(angle, toward: target, elapsed: 1.0 / 60)
            XCTAssertLessThan(next, angle + 0.0001, "always turning the same way")
            angle = next
        }
        let finalTarget = SeedCompass.needleAngle(bearing: 30, heading: 360)
        XCTAssertLessThan(abs(SeedCompass.unwrapped(finalTarget, from: angle) - angle), 15, "keeps up, small lag")
    }

    func testApproachClampsLongPauses() {
        let next = SeedCompass.approach(0, toward: 90, elapsed: 30)
        XCTAssertLessThan(next, 90, "a long sleep does not teleport")
        XCTAssertGreaterThan(next, 0)
        XCTAssertEqual(SeedCompass.approach(0, toward: 0.05, elapsed: 1.0 / 60), 0.05, "snaps when close")
        XCTAssertEqual(SeedCompass.approach(720, toward: 0, elapsed: 1.0 / 60), 720, "already there, unwrapped")
    }

    func testReadyBadgeCapsAtNinePlus() {
        XCTAssertEqual(QuestsReadyBadge.text(for: 3), "3")
        XCTAssertEqual(QuestsReadyBadge.text(for: 9), "9")
        XCTAssertEqual(QuestsReadyBadge.text(for: 12), "9+")
    }

    private let nearest = NearestSeed(distanceMeters: 400, bearing: .northEast)

    func testStateSelection() {
        let seed = Seed(id: UUID(), planterID: UUID(),
                        track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "Test", artistName: "Test"),
                        latitude: 43.66, longitude: -79.39, createdAt: .now, expiresAt: .now.addingTimeInterval(3600))
        XCTAssertEqual(SeedCompass.state(hasLocation: false, collectable: seed, nearestOnMap: nil, hint: .seed(nearest)),
                       .locationOff)
        XCTAssertEqual(SeedCompass.state(hasLocation: true, collectable: seed, nearestOnMap: nearest, hint: .unknown),
                       .inRange(seed), "a collectable seed wins")
        let onMap = NearestSeed(distanceMeters: 100, bearing: .south)
        XCTAssertEqual(SeedCompass.state(hasLocation: true, collectable: nil, nearestOnMap: onMap, hint: .seed(nearest)),
                       .pointing(onMap), "a seed already drawn beats the server's coarse answer")
        XCTAssertEqual(SeedCompass.state(hasLocation: true, collectable: nil, nearestOnMap: nil, hint: .seed(nearest)),
                       .pointing(nearest))
        XCTAssertEqual(SeedCompass.state(hasLocation: true, collectable: nil, nearestOnMap: nil, hint: .nothingNearby), .noSeeds)
        XCTAssertEqual(SeedCompass.state(hasLocation: true, collectable: nil, nearestOnMap: nil, hint: .unknown), .noSeeds)
    }

    // MARK: - Only seeds you could still collect (compass bug: it pointed at collected seeds)

    private let here = CLLocationCoordinate2D(latitude: 43.66, longitude: -79.39)
    private let viewer = UUID()

    /// A seed `north` metres north of `here`.
    private func seed(north metres: Double, planter: UUID = UUID(), collected: Bool = false,
                      expired: Bool = false) -> Seed {
        var seed = Seed(id: UUID(), planterID: planter,
                        track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "T", artistName: "A"),
                        latitude: here.latitude + metres / 111_320, longitude: here.longitude, createdAt: .now,
                        expiresAt: .now.addingTimeInterval(expired ? -60 : 3600))
        seed.isCollectedByMe = collected
        return seed
    }

    func testOnMapSkipsCollectedOwnAndExpired() {
        let seeds = [seed(north: 10, collected: true), seed(north: 20, planter: viewer),
                     seed(north: 30, expired: true), seed(north: 300, collected: true), seed(north: 900)]
        let pick = SeedCompass.onMap(seeds, from: here, viewer: viewer)
        XCTAssertNil(pick.collectable, "a collected, own or expired seed in reach is not 'in range'")
        XCTAssertEqual(pick.nearest?.distanceMeters, 900, "points past the collected seed at 300 m")
        XCTAssertEqual(pick.nearest?.bearing, .north)
    }

    func testOnMapPicksNearestUncollectedAndInRange() {
        let near = seed(north: 20)
        let pick = SeedCompass.onMap([seed(north: 5, collected: true), seed(north: 600), near], from: here, viewer: viewer)
        XCTAssertEqual(pick.collectable?.id, near.id)
    }

    func testNeedsHintWhenNothingOnTheMapIsLeft() {
        XCTAssertTrue(SeedCompass.needsHint([], viewer: viewer))
        XCTAssertTrue(SeedCompass.needsHint([seed(north: 10, collected: true), seed(north: 20, planter: viewer),
                                             seed(north: 30, expired: true)], viewer: viewer),
                      "a map of collected seeds still asks the server for the next one")
        XCTAssertFalse(SeedCompass.needsHint([seed(north: 10, collected: true), seed(north: 900)], viewer: viewer))
    }

    func testDistanceLabelFitsTheBoardsCases() {
        let english = Locale(identifier: "en_CA")
        XCTAssertEqual(NearestSeed(distanceMeters: 400, bearing: .north).distanceText(locale: english), "400 m")
        XCTAssertEqual(NearestSeed(distanceMeters: 1_200, bearing: .north).distanceText(locale: english), "1.2 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 12_000, bearing: .north).distanceText(locale: english), "12 km")
    }

    func testVoiceOver() {
        let english = Locale(identifier: "en_CA")
        XCTAssertEqual(SeedCompass.speech(for: .pointing(nearest), locale: english),
                       .init(label: "Nearest seed", value: "400 metres, north-east",
                             hint: "Shows you and the seed's area on the map"))
        XCTAssertEqual(SeedCompass.speech(for: .pointing(NearestSeed(distanceMeters: 2_400, bearing: .south)), locale: english).value,
                       "2.4 kilometres, south")
        XCTAssertEqual(SeedCompass.speech(for: .pointing(NearestSeed(distanceMeters: 12_000, bearing: .west)), locale: english).value,
                       "12 kilometres, west")
        XCTAssertEqual(SeedCompass.speech(for: .pointing(NearestSeed(distanceMeters: 300_000, bearing: .east)), locale: english).value,
                       "300 kilometres, east")
        XCTAssertEqual(SeedCompass.speech(for: .noSeeds).value, "None known nearby")
        XCTAssertEqual(SeedCompass.speech(for: .locationOff).hint, "Opens Settings")
    }

    func testFramingFitsBothWithPadding() {
        let user = CLLocationCoordinate2D(latitude: 43.66, longitude: -79.39)
        let target = SeedCompass.coarseTarget(from: user, nearest: NearestSeed(distanceMeters: 1_000, bearing: .north))
        // 1 m per point at 1,000 m camera distance, on a 400 × 800 pt map.
        let frame = SeedCompass.framing(user: user, target: target, radius: 75, heading: 0,
                                        viewSize: CGSize(width: 400, height: 800), padding: 60,
                                        currentDistance: 1_000, metersPerPoint: 1)
        // 1,150 m tall into 680 usable points.
        XCTAssertEqual(frame.distance, 1_000 * 1_150 / 680, accuracy: 5)
        XCTAssertEqual(frame.center.latitude, (user.latitude + target.latitude) / 2, accuracy: 1e-9)
        let turned = SeedCompass.framing(user: user, target: target, radius: 75, heading: 90,
                                         viewSize: CGSize(width: 400, height: 800), padding: 60,
                                         currentDistance: 1_000, metersPerPoint: 1)
        XCTAssertGreaterThan(turned.distance, frame.distance, "turned sideways, the narrow axis has to hold it")
    }

    func testIntroShowsOncePerAccount() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SeedCompassTests"))
        defaults.removePersistentDomain(forName: "SeedCompassTests")
        let me = UUID(), other = UUID()
        XCTAssertTrue(SeedCompassIntro.shouldShow(for: me, defaults: defaults))
        SeedCompassIntro.markShown(for: me, defaults: defaults)
        XCTAssertFalse(SeedCompassIntro.shouldShow(for: me, defaults: defaults))
        XCTAssertTrue(SeedCompassIntro.shouldShow(for: other, defaults: defaults))
    }
}
