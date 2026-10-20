import XCTest
import CoreLocation
@testable import Meadow

/// A seed picked from a stack keeps a marker animated until it is dismissed.
final class MarkerSelectionTests: XCTestCase {

    private func seed() -> Seed {
        Seed(id: UUID(), planterID: UUID(),
             track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "T", artistName: "A"),
             latitude: 43.659, longitude: -79.382,
             createdAt: Date(), expiresAt: Date().addingTimeInterval(3_600))
    }

    private func cluster(_ seeds: [Seed]) -> SeedCluster {
        SeedCluster(seeds: seeds, coordinate: seeds[0].coordinate)
    }

    func testOpenStackSelectsItsCluster() {
        let c = cluster([seed(), seed()])
        XCTAssertTrue(c.isSelected(openStackID: c.id, mysterySeedID: nil, playerSeedID: nil))
    }

    func testSongPickedFromStackKeepsClusterSelected() {
        let c = cluster([seed(), seed(), seed()])
        // Not the seed whose id names the cluster: the old code only matched singles.
        let picked = c.seeds.first { $0.id != c.id }!.id
        XCTAssertTrue(c.isSelected(openStackID: nil, mysterySeedID: nil, playerSeedID: picked))
    }

    func testSplitOutSeedMarkerIsSelectedAndNotItsNeighbour() {
        let a = seed(), b = seed()
        XCTAssertTrue(cluster([a]).isSelected(openStackID: nil, mysterySeedID: nil, playerSeedID: a.id))
        XCTAssertFalse(cluster([b]).isSelected(openStackID: nil, mysterySeedID: nil, playerSeedID: a.id))
    }

    func testMysteryInStackKeepsClusterSelected() {
        let a = seed(), c = cluster([a, seed()])
        XCTAssertTrue(c.isSelected(openStackID: nil, mysterySeedID: a.id, playerSeedID: nil))
    }

    func testDismissedEndsSelection() {
        let c = cluster([seed(), seed()])
        XCTAssertFalse(c.isSelected(openStackID: nil, mysterySeedID: nil, playerSeedID: nil))
    }
}
