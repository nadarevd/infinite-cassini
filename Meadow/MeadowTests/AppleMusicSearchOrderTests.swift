import XCTest
@testable import Meadow

/// Library songs lead an Apple Music search; the preview catalogue answers
/// only when Apple Music has nothing.
final class AppleMusicSearchOrderTests: XCTestCase {

    func testOrderRepeatsLimitAndFallback() {
        let library = [song("1"), song("2"), song("1")]
        let catalog = [song("2"), song("3"), song("4")]
        let merge = AppleMusicSearchOrder.merge
        check(merge(library, catalog, 10)?.map(\.providerTrackID) == ["1", "2", "3", "4"],
              "library first, then catalogue, no repeats")
        check(merge(library, catalog, 3)?.map(\.providerTrackID) == ["1", "2", "3"], "the limit holds")
        check(merge([], catalog, 10) == catalog, "no library keeps the catalogue")
        check(merge([], [], 10) == nil, "nothing at all falls back to previews")
    }

    private func song(_ id: String) -> MusicTrack {
        MusicTrack(provider: .appleMusic, providerTrackID: id, title: "Song \(id)", artistName: "Artist")
    }
}
