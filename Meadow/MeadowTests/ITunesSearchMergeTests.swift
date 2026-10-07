import XCTest
@testable import Meadow

/// How an artist query is recognised and how its songs join the plain search.
final class ITunesSearchMergeTests: XCTestCase {

    func testArtistKey() {
        check(ITunesSearchMerge.artistKey("Tyler, The Creator") == "tyler the creator", "comma dropped")
        check(ITunesSearchMerge.artistKey("  tyler the creator!! ") == "tyler the creator", "case and punctuation ignored")
        check(ITunesSearchMerge.artistKey("The Weeknd") == "weeknd", "a leading 'the' does not count")
        check(ITunesSearchMerge.artistKey("The") == "the", "a name that is only 'the' keeps it")
        check(ITunesSearchMerge.artistKey("Beyoncé") == "beyonce", "accents folded")
        check(ITunesSearchMerge.artistKey("Simon & Garfunkel") == ITunesSearchMerge.artistKey("simon and garfunkel"),
              "& reads as and")
    }

    func testQueryNamesArtist() {
        check(ITunesSearchMerge.queryNamesArtist("Tyler, the Creator", artistName: "Tyler, The Creator"), "exact")
        check(ITunesSearchMerge.queryNamesArtist("tyler the creator", artistName: "Tyler, The Creator"), "no comma")
        check(!ITunesSearchMerge.queryNamesArtist("tyler", artistName: "Tyler, The Creator"), "one shared word is not the artist")
        check(!ITunesSearchMerge.queryNamesArtist("Tyler the Creator See You Again", artistName: "Tyler, The Creator"),
              "artist plus a title is a song query")
        check(!ITunesSearchMerge.queryNamesArtist("!!", artistName: "!!"), "an empty key never matches")
    }

    func testMerge() {
        let artist = [track("1", "Yonkers", "Tyler, The Creator"),
                      track("2", "Yonkers", "Tyler, The Creator"),   // same song, another album
                      track("3", "EARFQUAKE", "Tyler, The Creator")]
        let search = [track("3", "EARFQUAKE", "Tyler, The Creator"),
                      track("4", "Baby Breath", "Kali Uchis")]
        check(ITunesSearchMerge.merge(artistSongs: artist, searchResults: search, limit: 10).map(\.providerTrackID)
              == ["1", "3", "4"], "artist songs first, repeats by id and by title dropped")
        check(ITunesSearchMerge.merge(artistSongs: artist, searchResults: search, limit: 2).map(\.providerTrackID)
              == ["1", "3"], "the limit holds")
        check(ITunesSearchMerge.merge(artistSongs: [], searchResults: search, limit: 10) == search,
              "no artist keeps the plain search")
    }

    private func track(_ id: String, _ title: String, _ artist: String) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: id, title: title,
                   artistName: artist, albumName: nil, artworkURL: nil, previewURL: nil,
                   genre: nil, durationMillis: nil, externalURL: nil)
    }
}
