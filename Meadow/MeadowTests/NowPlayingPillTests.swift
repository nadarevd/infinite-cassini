import XCTest
@testable import Meadow

/// What the pill shows and what a tap on it opens.
@MainActor
final class NowPlayingPillTests: XCTestCase {
    func testNothingPlayingOpensNothing() {
        let model = AppModel()
        check(!model.pillOpensCard, "no music, no card")
        model.openFromPill()
        XCTAssertEqual(model.seedPlayer.detent, .hidden)
    }

    func testUnplantedMusicAppSongOpensThePlantCard() {
        let model = AppModel()
        model.mockAppleMusic(Self.track("new"))
        check(model.isUnplantedNowPlaying, "no planting of it")
        check(model.plantableAppleTrack?.id == Self.track("new").id, "a store song can be planted")
        check(model.pillOpensCard, "the plant card is something to open")

        model.openFromPill()
        XCTAssertEqual(model.seedPlayer.detent, .card)
        XCTAssertNil(model.seedPlayer.seed)
    }

    func testLibraryOnlySongCannotBePlanted() {
        let model = AppModel()
        var track = Self.track("library")
        track.provider = .appleMusic
        model.mockAppleMusic(track)
        XCTAssertNil(model.plantableAppleTrack)
    }

    func testHeldSeedOpensItsCard() {
        let model = AppModel()
        let seed = Self.seed(trackID: "held")
        model.mockAppleMusic(seed.track)
        model.seedPlayer.open(seed)
        model.seedPlayer.collapseToPill()
        check(!model.isUnplantedNowPlaying, "the held seed plants it")
        XCTAssertEqual(model.openableSeed?.id, seed.id)

        model.openFromPill()
        XCTAssertEqual(model.seedPlayer.detent, .card)
        XCTAssertEqual(model.seedPlayer.seed?.id, seed.id)
    }

    func testNoPageWithoutSeed() {
        let player = SeedPlayer()
        player.open(Self.seed(trackID: "a"))
        player.set(.page)
        player.allowsPage = false
        XCTAssertEqual(player.detent, .card, "losing the page drops back to the card")
        player.set(.page)
        XCTAssertEqual(player.detent, .card)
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
