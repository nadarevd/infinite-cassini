import XCTest
import CoreLocation
@testable import Meadow

/// The walk-away-and-back bug: back home, the server refused the fetch as a
/// location jump (MW430), the map kept the seed from 1.5 km north, and a still
/// phone never sent the fix that would have tried again.
final class NearbyRefetchTests: XCTestCase {

    private let home = CLLocationCoordinate2D(latitude: 43.65905, longitude: -79.38245)
    private let north = MockFixtures.offset(CLLocationCoordinate2D(latitude: 43.65905, longitude: -79.38245),
                                            east: 0, north: 1_500)

    private func seed(at coordinate: CLLocationCoordinate2D) -> Seed {
        Seed(id: UUID(), planterID: UUID(),
             track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "Test", artistName: "Test"),
             latitude: coordinate.latitude, longitude: coordinate.longitude,
             createdAt: .now, expiresAt: .now.addingTimeInterval(3600))
    }

    func testAFailedFetchAtHomeDropsTheSeedsFromTheWalk() {
        let walkSeed = seed(at: north)
        let homeSeed = seed(at: MockFixtures.offset(home, east: 100, north: 0))
        let kept = NearbyRefetch.keptAfterFailure([walkSeed, homeSeed], at: home)
        XCTAssertEqual(kept.map(\.id), [homeSeed.id])
    }

    func testARefusedFetchIsRetriedWithoutANewFix() {
        XCTAssertNil(NearbyRefetch.retryDelay(afterFailures: 0))
        let first = try? XCTUnwrap(NearbyRefetch.retryDelay(afterFailures: 1))
        // 1.5 km must clear the server's 100 m/s check by the first retry.
        XCTAssertGreaterThanOrEqual(first ?? 0, 1_500 / 100)
        XCTAssertNotNil(NearbyRefetch.retryDelay(afterFailures: NearbyRefetch.retryDelays.count))
        XCTAssertNil(NearbyRefetch.retryDelay(afterFailures: NearbyRefetch.retryDelays.count + 1),
                     "it gives up eventually; the next fix tries again")
    }

    func testOnlyTheNewestFetchLands() {
        XCTAssertTrue(NearbyRefetch.isCurrent(fetch: 3, latestStarted: 3))
        XCTAssertFalse(NearbyRefetch.isCurrent(fetch: 2, latestStarted: 3),
                       "a slow fetch from the walk must not overwrite home")
    }
}
