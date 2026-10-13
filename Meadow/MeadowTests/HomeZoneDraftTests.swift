import XCTest
import MapKit
@testable import Meadow

/// Setting Home anywhere, not only where you stand: the radius handle's maths,
/// what a search result becomes, and what Save writes.
final class HomeZoneDraftTests: XCTestCase {

    // MARK: Snapping and clamping

    func testRadiusSnapsToFiftyMetreSteps() {
        XCTAssertEqual(HomeZoneDraft.snapped(224), 200)
        XCTAssertEqual(HomeZoneDraft.snapped(226), 250)
        XCTAssertEqual(HomeZoneDraft.snapped(650), 650)
    }

    func testRadiusStaysInsideTheLimits() {
        XCTAssertEqual(HomeZoneDraft.snapped(10), 100)
        XCTAssertEqual(HomeZoneDraft.snapped(-40), 100)
        XCTAssertEqual(HomeZoneDraft.snapped(5_000), 1_000)
        XCTAssertEqual(HomeZoneDraft.snapped(.nan), AutoPlantRule.HomeZone.defaultRadius)
        XCTAssertEqual(HomeZoneDraft.snapped(.infinity), AutoPlantRule.HomeZone.defaultRadius)
    }

    func testAccessibilityStepsMoveOneStepAndStopAtTheEnds() {
        XCTAssertEqual(HomeZoneDraft.stepped(200, by: 1), 250)
        XCTAssertEqual(HomeZoneDraft.stepped(200, by: -1), 150)
        XCTAssertEqual(HomeZoneDraft.stepped(1_000, by: 1), 1_000)
        XCTAssertEqual(HomeZoneDraft.stepped(100, by: -1), 100)
    }

    // MARK: Points and metres

    func testScaleIsMetresBetweenTwoPointsOverTheirDistance() {
        let start = CLLocationCoordinate2D(latitude: 45, longitude: -75)
        let end = CLLocationCoordinate2D(latitude: 45, longitude: -74.99)
        let metres = CLLocation(latitude: 45, longitude: -75)
            .distance(from: CLLocation(latitude: 45, longitude: -74.99))
        XCTAssertEqual(HomeZoneDraft.metresPerPoint(from: start, to: end, points: 100), metres / 100, accuracy: 0.0001)
        XCTAssertEqual(HomeZoneDraft.metresPerPoint(from: start, to: end, points: 0), 0)
    }

    func testPointsAndMetresRoundTrip() {
        XCTAssertEqual(HomeZoneDraft.points(for: 300, metresPerPoint: 2), 150)
        XCTAssertEqual(HomeZoneDraft.points(for: 300, metresPerPoint: 0), 0, "no scale yet draws nothing")
        let centre = CGPoint(x: 200, y: 300)
        XCTAssertEqual(HomeZoneDraft.radius(dragging: CGPoint(x: 350, y: 300), around: centre, metresPerPoint: 2), 300)
    }

    func testHandleDraggedInAnyDirectionMeasuresTheDistance() {
        let centre = CGPoint(x: 100, y: 100)
        // 3-4-5: 50 points away diagonally at 4 m a point is 200 m.
        XCTAssertEqual(HomeZoneDraft.radius(dragging: CGPoint(x: 130, y: 140), around: centre, metresPerPoint: 4), 200)
        XCTAssertEqual(HomeZoneDraft.radius(dragging: CGPoint(x: 70, y: 60), around: centre, metresPerPoint: 4), 200)
    }

    func testHandleDragSnapsAndClamps() {
        let centre = CGPoint.zero
        XCTAssertEqual(HomeZoneDraft.radius(dragging: CGPoint(x: 117, y: 0), around: centre, metresPerPoint: 2), 250,
                       "234 m snaps to 250")
        XCTAssertEqual(HomeZoneDraft.radius(dragging: CGPoint(x: 1, y: 0), around: centre, metresPerPoint: 2), 100)
        XCTAssertEqual(HomeZoneDraft.radius(dragging: CGPoint(x: 900, y: 0), around: centre, metresPerPoint: 2), 1_000)
    }

    // MARK: Search results

    func testSearchResultBecomesItsCoordinate() {
        let item = MKMapItem(location: CLLocation(latitude: 43.6532, longitude: -79.3832), address: nil)
        let coordinate = HomeZoneDraft.coordinate(of: item)
        XCTAssertEqual(coordinate?.latitude, 43.6532)
        XCTAssertEqual(coordinate?.longitude, -79.3832)
    }

    func testSearchResultWithoutAPlaceIsIgnored() {
        let nowhere = MKMapItem(location: CLLocation(latitude: 0, longitude: 0), address: nil)
        XCTAssertNil(HomeZoneDraft.coordinate(of: nowhere))
    }

    func testMovingHomeKeepsTheRadius() {
        var draft = HomeZoneDraft(latitude: 45, longitude: -75, radius: 400)
        draft.move(to: .init(latitude: 43.6532, longitude: -79.3832))
        XCTAssertEqual(draft, HomeZoneDraft(latitude: 43.6532, longitude: -79.3832, radius: 400))
        draft.move(to: .init(latitude: 200, longitude: 0))
        XCTAssertEqual(draft.latitude, 43.6532, "an invalid point never moves Home")
    }

    // MARK: Save

    func testEditingStartsFromTheSavedHome() {
        let saved = AutoPlantRule.HomeZone(latitude: 45.4, longitude: -75.7, radius: 350)
        XCTAssertEqual(HomeZoneDraft(saved).homeZone, saved)
    }

    func testSaveWritesTheSnappedZone() {
        let draft = HomeZoneDraft(latitude: 45.4, longitude: -75.7, radius: 333)
        XCTAssertEqual(draft.homeZone, AutoPlantRule.HomeZone(latitude: 45.4, longitude: -75.7, radius: 350))
    }

    func testSaveRefusesACentreOffTheEarth() {
        var draft = HomeZoneDraft(latitude: 45, longitude: -75)
        draft.latitude = .nan
        XCTAssertNil(draft.homeZone)
    }
}
