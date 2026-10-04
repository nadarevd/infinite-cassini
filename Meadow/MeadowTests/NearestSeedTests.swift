import XCTest
import CoreLocation
@testable import Meadow

/// Tests for the empty map's "nearest seed" hint (021).
///
/// The rounding and the compass are the privacy: the server applies them to
/// every answer and the demo world copies them, so both are pinned here at
/// their boundaries. The copy is pinned because it is what people read.
final class NearestSeedTests: XCTestCase {

    private let english = Locale(identifier: "en_CA")

    func testDistanceIsRoundedLikeTheServer() {
        XCTAssertEqual(NearestSeed.coarseDistance(2_449), 2_400)
        XCTAssertEqual(NearestSeed.coarseDistance(2_450), 2_500)
        XCTAssertEqual(NearestSeed.coarseDistance(9_949), 9_900)
        XCTAssertEqual(NearestSeed.coarseDistance(12_600), 13_000, "beyond 10 km, whole kilometres")
        XCTAssertEqual(NearestSeed.coarseDistance(20), 100, "never closer than 100 m")
    }

    func testDistanceText() {
        XCTAssertEqual(NearestSeed(distanceMeters: 400, bearing: .north).distanceText(locale: english), "400 m")
        XCTAssertEqual(NearestSeed(distanceMeters: 2_400, bearing: .north).distanceText(locale: english), "2.4 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 1_000, bearing: .north).distanceText(locale: english), "1.0 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 13_000, bearing: .north).distanceText(locale: english), "13 km")
        let french = Locale(identifier: "fr_CA")
        XCTAssertEqual(NearestSeed(distanceMeters: 2_400, bearing: .north).distanceText(locale: french),
                       "2,4 km", "the decimal separator follows the locale")
    }

    func testHeadlineAndDirection() {
        let nearest = NearestSeed(distanceMeters: 2_400, bearing: .northEast)
        check(nearest.headline.hasPrefix("The nearest seed is ") && nearest.headline.hasSuffix(" away"),
              "the headline names the distance")
        XCTAssertEqual(nearest.directionText, "Head north-east")
        XCTAssertEqual(NearestSeed(distanceMeters: 100, bearing: .southWest).directionText, "Head south-west")
    }

    func testCompassPointsOwnFortyFiveDegrees() {
        XCTAssertEqual(CompassPoint(degrees: 0), .north)
        XCTAssertEqual(CompassPoint(degrees: 22.4), .north)
        XCTAssertEqual(CompassPoint(degrees: 22.5), .northEast)
        XCTAssertEqual(CompassPoint(degrees: 90), .east)
        XCTAssertEqual(CompassPoint(degrees: 200), .south)
        XCTAssertEqual(CompassPoint(degrees: 292), .west)
        XCTAssertEqual(CompassPoint(degrees: 293), .northWest)
        XCTAssertEqual(CompassPoint(degrees: 350), .north)
        XCTAssertEqual(CompassPoint(degrees: -45), .northWest, "atan2 gives negatives west of north")
        XCTAssertEqual(CompassPoint(degrees: 720), .north)
    }

    func testEveryPointHasANameAndAnAngle() {
        XCTAssertEqual(CompassPoint.allCases.map(\.name),
                       ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"])
        XCTAssertEqual(CompassPoint.allCases.map(\.degrees), [0, 45, 90, 135, 180, 225, 270, 315])
        for point in CompassPoint.allCases {
            XCTAssertEqual(CompassPoint(degrees: point.degrees), point, "\(point) round-trips through its angle")
        }
    }

    func testAzimuth() {
        let here = CLLocationCoordinate2D(latitude: 43.65, longitude: -79.39)
        let north = CLLocationCoordinate2D(latitude: 43.66, longitude: -79.39)
        let east = CLLocationCoordinate2D(latitude: 43.65, longitude: -79.38)
        let southWest = CLLocationCoordinate2D(latitude: 43.64, longitude: -79.404)
        XCTAssertEqual(CompassPoint.azimuth(from: here, to: north), 0, accuracy: 0.01)
        XCTAssertEqual(CompassPoint.azimuth(from: here, to: east), 90, accuracy: 0.1)
        XCTAssertEqual(CompassPoint(degrees: CompassPoint.azimuth(from: here, to: southWest)), .southWest)
    }

    func testCoarsenedCombinesBoth() {
        XCTAssertEqual(NearestSeed.coarsened(metres: 2_404, azimuth: 44),
                       NearestSeed(distanceMeters: 2_400, bearing: .northEast))
    }

    func testDecodesTheServerRow() throws {
        let rows = try JSONDecoder().decode([NearestSeed].self,
                                            from: Data(#"[{"distance_m":2400,"bearing":"NE"}]"#.utf8))
        XCTAssertEqual(rows, [NearestSeed(distanceMeters: 2_400, bearing: .northEast)])
        XCTAssertTrue(try JSONDecoder().decode([NearestSeed].self, from: Data("[]".utf8)).isEmpty)
    }

    func testHintFromAnswer() {
        XCTAssertEqual(NearestSeedHint(nil), .nothingNearby)
        let nearest = NearestSeed(distanceMeters: 300, bearing: .east)
        XCTAssertEqual(NearestSeedHint(nearest), .seed(nearest))
    }

    func testPolicyStaysInsideTwentyAnHour() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        check(NearestSeedPolicy.shouldAsk(lastAskedAt: nil, now: start), "asks the first time")
        check(!NearestSeedPolicy.shouldAsk(lastAskedAt: start, now: start.addingTimeInterval(179)),
              "not again within three minutes")
        check(NearestSeedPolicy.shouldAsk(lastAskedAt: start, now: start.addingTimeInterval(180)),
              "again after three minutes")
        XCTAssertLessThanOrEqual(3600 / NearestSeedPolicy.minimumInterval, 20, "at most 20 an hour")
    }
}
