import XCTest
@testable import Meadow

final class LocationTrackingRuleTests: XCTestCase {
    func testTracksInForegroundOrDuringASessionOnly() {
        XCTAssertTrue(LocationService.mayTrack(isForeground: true, inBackgroundSession: false))
        XCTAssertTrue(LocationService.mayTrack(isForeground: false, inBackgroundSession: true),
                      "auto-collect keeps running in the background")
        XCTAssertFalse(LocationService.mayTrack(isForeground: false, inBackgroundSession: false),
                       "a background launch must not hold location")
    }
}
