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

/// Seeds planted by someone else used to appear only after a relaunch: the
/// map fetched at launch and after 150 m of walking, never on a timer.
final class NearbyFreshnessTests: XCTestCase {

    func testStaleness() {
        let t0 = Date(timeIntervalSinceReferenceDate: 1_000)
        check(NearbyRefetch.isStale(fetchedAt: nil, now: t0, maxAge: 20), "never fetched is due")
        check(!NearbyRefetch.isStale(fetchedAt: t0, now: t0 + 19, maxAge: 20), "19 s old is fresh")
        check(NearbyRefetch.isStale(fetchedAt: t0, now: t0 + 20, maxAge: 20), "20 s old is due")
        check(NearbyRefetch.refreshInterval <= 30, "a seed planted nearby shows within half a minute")
        check(60 / NearbyRefetch.refreshInterval <= 6, "the timer stays far inside the map's budget")
    }

    func testNotUnderAFingerOrAFling() {
        check(!NearbyRefetch.mayRefresh(touching: true, cameraSettled: true, following: true), "never under a finger")
        check(!NearbyRefetch.mayRefresh(touching: false, cameraSettled: false, following: false),
              "not while a flung map is still moving")
        check(NearbyRefetch.mayRefresh(touching: false, cameraSettled: false, following: true),
              "a follow glide does not hold it off")
        check(NearbyRefetch.mayRefresh(touching: false, cameraSettled: true, following: false), "a resting map refreshes")
    }
}
