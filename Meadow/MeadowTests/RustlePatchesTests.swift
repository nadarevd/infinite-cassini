import XCTest
import MapKit
@testable import Meadow

/// The multi-area rustle experiment: `seed_areas` decoding, the fallback to
/// the nearest area, which patches mount and gust, and the throttle.
final class RustlePatchesTests: XCTestCase {
    private let here = CLLocationCoordinate2D(latitude: 43.6532, longitude: -79.3832)

    private func area(north: Double, east: Double = 0) -> SeedArea {
        SeedArea(center: CLLocationCoordinate2D(latitude: here.latitude + north / 111_320,
                                                longitude: here.longitude + east / 80_000),
                 radiusMeters: 75)
    }

    // MARK: - Decoding

    func testDecodesRowsAndSkipsBrokenOnes() throws {
        let json = """
        [{"area_lat": 43.65, "area_lng": -79.38, "area_radius_m": 75},
         {"area_lat": 43.66, "area_lng": -79.39, "area_radius_m": 75.0},
         {"area_lat": 43.67, "area_radius_m": 75},
         {"area_lat": null, "area_lng": -79.38, "area_radius_m": 75},
         {"area_lat": 95, "area_lng": -79.38, "area_radius_m": 75},
         {"area_lat": 43.68, "area_lng": -79.38, "area_radius_m": 0},
         "nonsense"]
        """
        let rows = try JSONDecoder().decode([SeedAreaRow].self, from: Data(json.utf8))
        let areas = rows.compactMap(\.area)
        XCTAssertEqual(areas.count, 2, "only the two whole rows")
        XCTAssertEqual(areas[0].center.latitude, 43.65)
        XCTAssertEqual(areas[0].radiusMeters, 75)
    }

    func testEmptyAnswerDecodes() throws {
        XCTAssertTrue(try JSONDecoder().decode([SeedAreaRow].self, from: Data("[]".utf8)).isEmpty)
    }

    // MARK: - Fallback

    func testMissingRPCFallsBackToTheNearestArea() {
        let nearest = area(north: 400)
        XCTAssertEqual(RustlePatches.areas(fetched: nil, nearest: nearest), [nearest])
        XCTAssertEqual(RustlePatches.areas(fetched: nil, nearest: nil), [])
    }

    func testNearestIsAddedWhenTheListMissedIt() {
        let nearest = area(north: 3_000)
        let listed = [area(north: 400), area(north: 800)]
        XCTAssertEqual(RustlePatches.areas(fetched: listed, nearest: nearest), [nearest] + listed)
        XCTAssertEqual(RustlePatches.areas(fetched: listed, nearest: listed[0]), listed, "never twice")
        XCTAssertEqual(RustlePatches.areas(fetched: [], nearest: nil), [])
    }

    // MARK: - Culling, merging, cap

    func testOnlyAreasOnScreenMount() {
        let region = MKCoordinateRegion(center: here, latitudinalMeters: 1_000, longitudinalMeters: 1_000)
        let near = area(north: 300)
        let edge = area(north: 650) // inside the quarter margin
        let far = area(north: 5_000)
        let patches = RustlePatches.patches([near, edge, far], nearest: near, region: region, metersPerPoint: 1)
        XCTAssertEqual(patches.map(\.area), [near, edge])
        XCTAssertEqual(patches.map(\.isNearest), [true, false])
    }

    func testCloseAreasMergeWhenZoomedOut() {
        let areas = [area(north: 300), area(north: 450), area(north: 1_500)]
        let street = RustlePatches.patches(areas, nearest: nil, region: nil, metersPerPoint: 1)
        XCTAssertEqual(street.count, 3, "36 m apart is plenty at street zoom")
        let far = RustlePatches.patches(areas, nearest: nil, region: nil, metersPerPoint: 10)
        XCTAssertEqual(far.map(\.area), [areas[0], areas[2]], "the nearer of two overlapping patches stays")
    }

    func testAtMostEightGustAndTheNearestOnesDo() {
        let areas = (0..<20).map { area(north: Double(200 + $0 * 160)) }
        let patches = RustlePatches.patches(areas, nearest: areas[0], region: nil, metersPerPoint: 1)
        XCTAssertEqual(patches.count, 20, "the rest stay on the map, still")
        XCTAssertEqual(patches.filter(\.animates).count, RustlePatches.maxAnimating)
        XCTAssertTrue(patches.prefix(RustlePatches.maxAnimating).allSatisfy(\.animates))
    }

    // MARK: - Cadence

    func testPatchesStartOutOfStep() {
        var generator = SystemRandomNumberGenerator()
        XCTAssertEqual(Rustle.firstDelay(isNearest: true, using: &generator), Rustle.firstDelay)
        let starts = (0..<40).map { _ in Rustle.firstDelay(isNearest: false, using: &generator) }
        for start in starts {
            XCTAssertTrue((Rustle.firstDelay..<(Rustle.firstDelay + Rustle.interval.upperBound)).contains(start))
        }
        XCTAssertGreaterThan(Set(starts.map { ($0 * 10).rounded() }).count, 10, "spread, not in step")
        XCTAssertGreaterThan((starts.max() ?? 0) - (starts.min() ?? 0), 3)
    }

    // MARK: - Throttle

    func testAsksAtMostEveryThreeMinutesUnlessFarAway() {
        let now = Date.now
        XCTAssertTrue(RustlePatches.shouldAsk(last: nil, here: here, now: now))
        let last = (at: now, from: here)
        let soon = now.addingTimeInterval(60)
        XCTAssertFalse(RustlePatches.shouldAsk(last: last, here: area(north: 300).center, now: soon))
        XCTAssertTrue(RustlePatches.shouldAsk(last: last, here: area(north: 600).center, now: soon), "a jump")
        XCTAssertTrue(RustlePatches.shouldAsk(last: last, here: here, now: now.addingTimeInterval(180)))
    }

    // MARK: - Demo world

    func testMockCellsMatchTheServerContract() {
        let seeds = [
            area(north: 50).center,            // inside the discovery radius
            area(north: 700).center,
            area(north: 705).center,           // same cell as the one above
            area(north: 1_000).center,
            area(north: 3_000).center          // past 2 km
        ]
        let cells = RustlePatches.cells(of: seeds, around: here, radius: 2_000)
        XCTAssertEqual(cells.count, 2)
        XCTAssertEqual(cells[0], SeedArea.cell(containing: seeds[1]), "nearest first")
        XCTAssertEqual(cells[1], SeedArea.cell(containing: seeds[3]))
        XCTAssertTrue(cells.allSatisfy { $0.radiusMeters == 75 })
    }

    func testMockKeepsACellWithOneSeedOutsideTheRadius() {
        // One seed 450 m out and one 510 m out, in cells that may coincide:
        // a cell is dropped only when every seed in it is inside 500 m.
        let inside = area(north: 450).center
        let outside = area(north: 510).center
        let cells = RustlePatches.cells(of: [inside, outside], around: here, radius: 2_000)
        XCTAssertTrue(cells.contains(SeedArea.cell(containing: outside)))
        if SeedArea.cell(containing: inside) != SeedArea.cell(containing: outside) {
            XCTAssertFalse(cells.contains(SeedArea.cell(containing: inside)))
        }
    }
}
