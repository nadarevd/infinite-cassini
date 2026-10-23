import XCTest
@testable import Meadow

final class PlayerPageLayoutTests: XCTestCase {
    func testTallPagesKeepFigmaCover() {
        XCTAssertEqual(PlayerPageMetrics(height: 820, isAccessibilitySize: false).cover, 220)
        XCTAssertEqual(PlayerPageMetrics(height: 0, isAccessibilitySize: false).cover, 220, "before first layout")
    }

    func testShortPagesShrinkTheCoverSoTheThreadStartsHigher() {
        let mini = PlayerPageMetrics(height: 750, isAccessibilitySize: false)
        let se = PlayerPageMetrics(height: 620, isAccessibilitySize: false)
        XCTAssertLessThan(mini.cover, 220)
        XCTAssertLessThan(se.cover, mini.cover)
        XCTAssertLessThan(se.top, mini.top)
    }

    func testAccessibilitySizesCapTheCover() {
        XCTAssertEqual(PlayerPageMetrics(height: 820, isAccessibilitySize: true).cover, 140)
        XCTAssertLessThanOrEqual(PlayerPageMetrics(height: 620, isAccessibilitySize: true).cover, 140)
    }

    func testPlaceLineShowsNamesOnly() {
        XCTAssertEqual(PlanterRow.place(of: seed(place: " Trinity Bellwoods Park, Toronto ")),
                       "Trinity Bellwoods Park, Toronto")
        XCTAssertNil(PlanterRow.place(of: seed(place: nil)))
        XCTAssertNil(PlanterRow.place(of: seed(place: "  ")))
        XCTAssertNil(PlanterRow.place(of: seed(place: "43.6532, -79.3832")))
        XCTAssertNil(PlanterRow.place(of: seed(place: "43.65° N, 79.38° W")))
    }

    private func seed(place: String?) -> Seed {
        Seed(id: UUID(), planterID: UUID(), track: MockFixtures.fallbackTrack(for: MockFixtures.nearbyBlueprints[0]),
             message: nil, latitude: 43.66, longitude: -79.38,
             createdAt: .now, expiresAt: .now.addingTimeInterval(86_400),
             pickUpCount: 0, likeCount: 0, placeName: place)
    }
}
