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
