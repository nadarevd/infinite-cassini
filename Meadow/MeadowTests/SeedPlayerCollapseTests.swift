import XCTest
@testable import Meadow

@MainActor
final class SeedPlayerCollapseTests: XCTestCase {
    func testCollapsesLargerDetentsToPill() {
        for detent in [SeedPlayer.Detent.card, .full, .expanded] {
            let player = SeedPlayer()
            player.set(detent)
            player.collapseToPill()
            XCTAssertEqual(player.detent, .pill)
        }
    }

    func testLeavesHiddenAndPillAlone() {
        let player = SeedPlayer()
        player.collapseToPill()
        XCTAssertEqual(player.detent, .hidden)
        player.showPill()
        player.collapseToPill()
        XCTAssertEqual(player.detent, .pill)
    }

    /// Open a seed on Explore, switch tabs, play a profile's repeat song: the
    /// pill shows the new song, so expanding must not reopen the old seed.
    func testNewSongAtPillDropsStaleSeed() {
        let player = SeedPlayer()
        let bts = Self.seed(trackID: "bts")
        player.open(bts)
        player.collapseToPill()

        player.playbackChanged(to: Self.track("repeat"))

        XCTAssertNil(player.seed)
        XCTAssertFalse(player.isDescribing)
        XCTAssertEqual(player.detent, .pill)
    }

    func testSameSongOrOpenCardKeepsSeed() {
        let player = SeedPlayer()
        let bts = Self.seed(trackID: "bts")
        player.open(bts)
        player.collapseToPill()
        player.playbackChanged(to: bts.track)
        XCTAssertEqual(player.seed?.id, bts.id)

        // An open card is what is being looked at, whatever plays under it.
        player.open(bts)
        player.set(.card)
        player.playbackChanged(to: Self.track("other"))
        XCTAssertEqual(player.seed?.id, bts.id)
    }

    /// Repeat song playing, open a seed over it without playing it, dismiss to
    /// the pill: the pill shows the repeat song, so it must expand into it.
    func testSeedOpenedOverMusicIsDroppedWhenDismissedToPill() {
        let player = SeedPlayer()
        let repeatTrack = Self.track("repeat")
        player.showPill()
        player.open(Self.seed(trackID: "bts"))
        player.set(.card)

        player.set(.pill)
        player.playbackChanged(to: repeatTrack)

        XCTAssertNil(player.seed)
    }

    func testNothingPlayingKeepsTappedSeed() {
        let player = SeedPlayer()
        let bts = Self.seed(trackID: "bts")
        player.open(bts)
        player.collapseToPill()
        player.playbackChanged(to: nil)
        XCTAssertEqual(player.seed?.id, bts.id)
    }

    private static func track(_ id: String) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: id, title: id, artistName: "Artist",
                   artworkURL: nil, previewURL: nil)
    }

    private static func seed(trackID: String) -> Seed {
        let now = Date()
        var seed = Seed(id: UUID(), planterID: UUID(), track: track(trackID), message: nil,
                        latitude: 0, longitude: 0, createdAt: now,
                        expiresAt: now.addingTimeInterval(86_400))
        seed.placeIDs = []
        return seed
    }
}
