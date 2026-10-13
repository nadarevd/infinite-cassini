import XCTest
@testable import Meadow

/// How the Music app's bare store id becomes a song with a cover: the
/// owner's report of auto-planted seeds with a music note for art.
final class NowPlayingResolverTests: XCTestCase {

    private static let cover = URL(string: "https://example.com/cover.jpg")!

    private static func song(_ id: String, _ title: String = "Tonight", _ artist: String = "Jin",
                             cover: URL? = cover) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: id, title: title, artistName: artist,
                   albumName: "Happy", artworkURL: cover)
    }

    private func resolver(_ lookups: [NowPlayingResolver.ByID],
                          search: NowPlayingResolver.Search? = nil) -> NowPlayingResolver {
        NowPlayingResolver(lookups: lookups, search: search, retryDelays: [.milliseconds(1)])
    }

    func testFirstLookupWithACoverWins() async {
        let found = await resolver([{ _ in Self.song("7") }, { _ in XCTFail("not needed"); return nil }])
            .resolve(storeID: "7", title: "Tonight", artist: "Jin")
        check(found?.artworkURL == Self.cover && found?.albumName == "Happy", "the cover and album come back")
    }

    func testFallsBackToTheNextLookup() async {
        let found = await resolver([{ _ in throw MusicCatalogError.badResponse }, { _ in Self.song("7") }])
            .resolve(storeID: "7", title: "", artist: "")
        check(found?.title == "Tonight", "a failed lookup falls through to the next, and names the song")
    }

    func testSearchByTitleAndArtistKeepsTheStoreID() async {
        let other = Self.song("999", "TONIGHT", "jin")
        let found = await resolver([{ _ in nil }], search: { _ in [Self.song("1", "Tonight", "Someone Else"), other] })
            .resolve(storeID: "7", title: "Tonight", artist: "Jin")
        check(found?.providerTrackID == "7", "the planted id stays the one that is playing")
        check(found?.artworkURL == Self.cover, "with the matched song's cover")
    }

    func testRetriesBeforeGivingUp() async {
        let attempts = Counter()
        let found = await resolver([{ _ in
            await attempts.add() < 2 ? nil : Self.song("7")
        }]).resolve(storeID: "7", title: "Tonight", artist: "Jin")
        check(found != nil, "a lookup that answers on the retry still resolves")
    }

    func testNothingFoundIsNil() async {
        let found = await resolver([{ _ in nil }], search: { _ in [Self.song("1", "Other", "Jin")] })
            .resolve(storeID: "7", title: "Tonight", artist: "Jin")
        check(found == nil, "a different song is not a match")
    }

    func testCoverlessCopyIsTheLastResort() async {
        let found = await resolver([{ _ in Self.song("7", cover: nil) }])
            .resolve(storeID: "7", title: "Tonight", artist: "Jin")
        check(found?.providerTrackID == "7" && found?.artworkURL == nil, "better than nothing")
    }
}

private actor Counter {
    private var value = 0
    func add() -> Int { value += 1; return value }
}
