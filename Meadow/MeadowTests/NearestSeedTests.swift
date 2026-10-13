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
        XCTAssertEqual(NearestSeed.coarseDistance(99_400), 99_000)
        XCTAssertEqual(NearestSeed.coarseDistance(304_900), 300_000, "beyond 100 km, 10 km steps (035)")
    }

    func testDistanceText() {
        XCTAssertEqual(NearestSeed(distanceMeters: 400, bearing: .north).distanceText(locale: english), "400 m")
        XCTAssertEqual(NearestSeed(distanceMeters: 2_400, bearing: .north).distanceText(locale: english), "2.4 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 1_000, bearing: .north).distanceText(locale: english), "1 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 13_000, bearing: .north).distanceText(locale: english), "13 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 300_000, bearing: .north).distanceText(locale: english), "300 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 1_200_000, bearing: .north).distanceText(locale: english), "1,200 km")
        let french = Locale(identifier: "fr_CA")
        XCTAssertEqual(NearestSeed(distanceMeters: 2_400, bearing: .north).distanceText(locale: french),
                       "2,4 km", "the decimal separator follows the locale")
    }

    func testAreaDecodesWhenPresent() throws {
        let json = #"[{"distance_m":400,"bearing":"NE","area_lat":43.665,"area_lng":-79.384,"area_radius_m":75}]"#
        let rows = try JSONDecoder().decode([NearestSeed].self, from: Data(json.utf8))
        XCTAssertEqual(rows.first?.area?.radiusMeters, 75)
        XCTAssertEqual(rows.first?.area?.center.latitude, 43.665)
    }

    func testAreaIsNilFromAnOlderServerOrWhenNull() throws {
        let old = #"[{"distance_m":400,"bearing":"NE"}]"#
        XCTAssertNil(try JSONDecoder().decode([NearestSeed].self, from: Data(old.utf8)).first?.area)
        let nulls = #"[{"distance_m":400,"bearing":"NE","area_lat":null,"area_lng":null,"area_radius_m":null}]"#
        let row = try JSONDecoder().decode([NearestSeed].self, from: Data(nulls.utf8)).first
        XCTAssertNil(row?.area)
        XCTAssertEqual(row?.distanceMeters, 400, "the rest still decodes")
    }

    func testAreaCellIsFixedAndHoldsThePoint() {
        let point = CLLocationCoordinate2D(latitude: 43.6626, longitude: -79.3874)
        let cell = SeedArea.cell(containing: point)
        XCTAssertEqual(cell, SeedArea.cell(containing: CLLocationCoordinate2D(latitude: cell.center.latitude + 0.0001,
                                                                             longitude: cell.center.longitude)),
                       "nearby points share the cell: nothing to average")
        let metres = CLLocation(latitude: point.latitude, longitude: point.longitude)
            .distance(from: CLLocation(latitude: cell.center.latitude, longitude: cell.center.longitude))
        check(metres <= 75 * 1.5, "the centre is within the cell's half-diagonal")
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

    func testPolicyAsksEveryThirtySeconds() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        check(NearestSeedPolicy.shouldAsk(asked: [], now: start), "asks the first time")
        check(!NearestSeedPolicy.shouldAsk(asked: [start], now: start.addingTimeInterval(29)),
              "not again within 30 s")
        check(NearestSeedPolicy.shouldAsk(asked: [start], now: start.addingTimeInterval(30)),
              "again after 30 s")
        check(NearestSeedPolicy.shouldAsk(asked: [start], afterCollect: true, now: start.addingTimeInterval(1)),
              "straight away after a collect")
        XCTAssertLessThanOrEqual(3600 / NearestSeedPolicy.minimumInterval, 120, "the timer alone stays inside 120 an hour")
    }

    func testPolicyNeverPassesTheHourlyLimitEvenAfterCollects() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertLessThan(NearestSeedPolicy.hourlyBudget, 120)
        let full = (0..<NearestSeedPolicy.hourlyBudget).map { start.addingTimeInterval(Double($0)) }
        let now = start.addingTimeInterval(600)
        check(!NearestSeedPolicy.shouldAsk(asked: full, afterCollect: true, now: now),
              "a collect cannot spend past the budget")
        check(!NearestSeedPolicy.shouldAsk(asked: full, now: now), "nor can the timer")
        check(NearestSeedPolicy.shouldAsk(asked: full, now: start.addingTimeInterval(3600 + 200)),
              "an hour on, the budget is back")
        XCTAssertEqual(NearestSeedPolicy.pruned(full + [now], now: start.addingTimeInterval(3600 + 200)), [now])
    }

    private struct Refused: Error {}

    func testRefusalOrFailureKeepsTheLastAnswer() {
        let last = NearestSeedHint.seed(NearestSeed(distanceMeters: 800, bearing: .west))
        check(last.updated(with: .failure(Refused())) == last, "MW429 or a network failure keeps it")
        check(NearestSeedHint.searching.updated(with: .failure(Refused())) == .searching,
              "searching stays searching until an answer")
        let next = NearestSeed(distanceMeters: 300, bearing: .east)
        check(last.updated(with: .success(next)) == .seed(next), "an answer replaces it")
        check(NearestSeedHint.searching.updated(with: .success(nil)) == .nothingNearby, "a real empty answer is none")
    }

    func testAfterCollectingKeepsOnlyAnotherSeed() {
        let collected = CLLocationCoordinate2D(latitude: 45.42, longitude: -75.70)
        let sameCell = SeedArea.cell(containing: collected)
        let farCell = SeedArea.cell(containing: CLLocationCoordinate2D(latitude: 45.43, longitude: -75.70))
        let elsewhere = NearestSeedHint.seed(NearestSeed(distanceMeters: 1_100, bearing: .north, area: farCell))
        check(elsewhere.afterCollecting(at: collected) == elsewhere, "another seed's area: keep pointing")
        let same = NearestSeedHint.seed(NearestSeed(distanceMeters: 100, bearing: .north, area: sameCell))
        check(same.afterCollecting(at: collected) == .searching, "the collected seed's area: searching")
        let noArea = NearestSeedHint.seed(NearestSeed(distanceMeters: 100, bearing: .north))
        check(noArea.afterCollecting(at: collected) == .searching, "no area, cannot tell: searching")
        check(elsewhere.afterCollecting(at: nil) == .searching, "no collected spot, cannot tell: searching")
        check(NearestSeedHint.nothingNearby.afterCollecting(at: collected) == .nothingNearby, "none stays none")
        check(SeedCompass.state(hasLocation: true, collectable: nil, nearestOnMap: nil, hint: .searching) == .searching,
              "the compass shows searching")
        XCTAssertEqual(SeedCompass.speech(for: .searching).value, "Looking for the next seed")
    }
}
