import XCTest
import CoreLocation
import MapKit
@testable import Meadow

/// Your own seeds on the map anywhere, drawn only, beside the nearby ones.
@MainActor
final class OwnSeedsOnMapTests: XCTestCase {

    private let me = UUID()
    private let here = CLLocationCoordinate2D(latitude: 43.65905, longitude: -79.38245)
    private let now = Date(timeIntervalSinceReferenceDate: 10_000)

    private func seed(_ planter: UUID?, east: Double = 0, north: Double = 0,
                      expiresIn: TimeInterval = 3_600, id: UUID = UUID()) -> Seed {
        let spot = MockFixtures.offset(here, east: east, north: north)
        return Seed(id: id, planterID: planter,
                    track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "T", artistName: "A"),
                    latitude: spot.latitude, longitude: spot.longitude,
                    createdAt: now.addingTimeInterval(-60), expiresAt: now.addingTimeInterval(expiresIn))
    }

    func testFarOwnSeedsJoinTheMapAndNearbyWins() {
        let shared = UUID()
        let nearbyCopy = seed(me, id: shared)
        let ownCopy = seed(me, id: shared)
        let far = seed(me, east: 10_000)
        let far2 = seed(me, north: -8_000)
        let result = OwnSeedsOnMap.far(own: [ownCopy, far, far2], nearby: [nearbyCopy], viewer: me, now: now,
                                       skin: nil, shape: nil)
        check(Set(result.map(\.id)) == [far.id, far2.id], "far own seeds join; the one nearby already has is not doubled")
    }

    func testOnlyLiveSeedsOfYourOwn() {
        let expired = seed(me, east: 10_000, expiresIn: -1)
        let stranger = seed(UUID(), east: 10_000)
        let mine = seed(me, east: 10_000)
        let result = OwnSeedsOnMap.far(own: [expired, stranger, mine, mine], nearby: [], viewer: me, now: now,
                                       skin: nil, shape: nil)
        check(result.map(\.id) == [mine.id], "only your live seeds, each once")
        check(OwnSeedsOnMap.far(own: [mine], nearby: [], viewer: nil, now: now, skin: nil, shape: nil).isEmpty,
              "signed out: none")
    }

    func testFarSeedsWearYourMarker() {
        let mine = seed(me, east: 10_000)
        let result = OwnSeedsOnMap.far(own: [mine], nearby: [], viewer: me, now: now, skin: .metallicGold, shape: .square)
        check(result.first?.planterMarkerSkin == .metallicGold && result.first?.planterMarkerShape == .square,
              "drawn in your current skin and shape")
    }

    func testDrawableKeepsNearAndOnScreen() {
        let near = seed(UUID(), east: 300)
        let onScreen = seed(me, east: 10_000)
        let offScreen = seed(me, east: -30_000)
        let region = MKCoordinateRegion(center: MockFixtures.offset(here, east: 10_000, north: 0),
                                        latitudinalMeters: 2_000, longitudinalMeters: 2_000)
        let kept = OwnSeedsOnMap.drawable([near, onScreen, offScreen], user: here, region: region)
        check(Set(kept.map(\.id)) == [near.id, onScreen.id], "near you and around the screen; far off screen waits")
        check(OwnSeedsOnMap.drawable([offScreen], user: here, region: nil).count == 1, "no settled camera yet: all")
    }
}
