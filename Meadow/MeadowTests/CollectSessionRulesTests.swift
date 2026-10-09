import CoreLocation
import XCTest
@testable import Meadow

@MainActor
final class CollectSessionRulesTests: XCTestCase {
    private func blocker(_ authorization: CLAuthorizationStatus?, lowPower: Bool = false,
                         autoCollect: Bool = true, activities: Bool = true) -> CollectSession.Blocker? {
        CollectSession.blocker(authorization: authorization, isLowPower: lowPower,
                               autoCollectEnabled: autoCollect, activitiesEnabled: activities)
    }

    func testRunsOnlyWithAlwaysAndEverythingOn() {
        check(blocker(.authorizedAlways) == nil, "Always with everything on runs")
        check(blocker(.authorizedWhenInUse) == .needsAlways, "While Using would need the blue pill")
        check(blocker(.denied) == .needsAlways, "no location, no session")
        check(blocker(.authorizedAlways, lowPower: true) == .lowPower, "Low Power Mode stops it")
        check(blocker(.authorizedAlways, autoCollect: false) == .autoCollectOff, "the setting off stops it")
        check(blocker(.authorizedAlways, activities: false) == .liveActivitiesOff,
              "no Live Activity means nothing would show it is on")
    }

    func testUnreportedAuthorizationWaitsAndNeverEnds() {
        check(blocker(nil) == .locationUnknown, "before iOS reports, nothing is decided")
        check(!CollectSession.Blocker.locationUnknown.endsSession, "the placeholder never ends a session")
        check(CollectSession.Blocker.needsAlways.endsSession, "a real answer does")
        check(blocker(nil, autoCollect: false) == .autoCollectOff, "known blockers still come first")
    }

        func testLosingAlwaysEndsForThatReason() {
        check(CollectSession.Blocker.needsAlways.endReason == .lostAlways, "revoked access says so")
        check(CollectSession.Blocker.lowPower.endReason == .lowPower, "low power says so")
    }

    func testStillnessIgnoresDriftAndCountsRealMoves() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var clock = StillnessClock(now: start)
        func fix(north metres: Double, at seconds: TimeInterval) -> CLLocation {
            CLLocation(coordinate: CLLocationCoordinate2D(latitude: 43.65 + metres / 111_000, longitude: -79.38),
                       altitude: 0, horizontalAccuracy: 10, verticalAccuracy: 10,
                       timestamp: start.addingTimeInterval(seconds))
        }
        clock.record(fix(north: 0, at: 60))
        check(clock.movedAt == start.addingTimeInterval(60), "the first fix anchors")
        clock.record(fix(north: 40, at: 600))
        check(clock.movedAt == start.addingTimeInterval(60), "GPS drift on a table is not a walk")
        clock.record(fix(north: 150, at: 900))
        check(clock.movedAt == start.addingTimeInterval(900), "leaving the circle is")
    }
}
