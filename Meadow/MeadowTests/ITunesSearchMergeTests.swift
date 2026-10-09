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
        check(merge(artistSongs: artist, searchResults: search, limit: 10).map(\.providerTrackID)
              == ["1", "3", "4"], "artist songs first, repeats by id and by title dropped")
        check(merge(artistSongs: artist, searchResults: search, limit: 2).map(\.providerTrackID)
              == ["1", "3"], "the limit holds")
        check(merge(artistSongs: [], searchResults: search, limit: 10) == search,
              "no artist keeps the plain search")
    }

    /// A query that is a song title and also some artist's name keeps the
    /// plain search first, so the song meant survives the cap.
    func testSongTitleThatIsAlsoAnArtist() {
        checkTitleWins("Blinding Lights", impostor: "Blinding Lights", track("10", "Blinding Lights", "The Weeknd"))
        checkTitleWins("Despacito", impostor: "Despacito", track("20", "Despacito (feat. Daddy Yankee)", "Luis Fonsi"))
        checkTitleWins("Bésame mucho", impostor: "Besame Mucho", track("30", "Bésame Mucho", "Andrea Bocelli"))
    }

    private func checkTitleWins(_ query: String, impostor: String, _ original: MusicTrack,
                                line: UInt = #line) {
        let artist = (1...9).map { track("a\($0)", "Lounge \($0)", impostor) }
        let search = [track("s1", "\(query) (Remix)", "Someone"), original]
            + (2...20).map { track("s\($0 + 1)", "Other \($0)", "Band \($0)") }
        let merged = ITunesSearchMerge.merge(query: query, artistSongs: artist, searchResults: search, limit: 9)
        check(merged.first == search.first, "\(query): the plain search leads", line: line)
        check(merged.contains(original), "\(query): the original survives the cap", line: line)
    }

    private func merge(artistSongs: [MusicTrack], searchResults: [MusicTrack], limit: Int) -> [MusicTrack] {
        ITunesSearchMerge.merge(query: "Tyler, the Creator", artistSongs: artistSongs,
                                searchResults: searchResults, limit: limit)
    }

    func testOwnSongsBeforeFeatures() {
        let artist = [track("1", "We Will Rock You (Radio Edit)", "Five & Queen"),
                      track("2", "Bohemian Rhapsody", "Queen")]
        check(ITunesSearchMerge.merge(query: "Queen", artistSongs: artist, searchResults: [], limit: 10)
              .map(\.providerTrackID) == ["2", "1"], "credited to the artist alone first")
    }

    func testTitleKey() {
        check(ITunesSearchMerge.titleKey("Despacito (feat. Daddy Yankee)") == "despacito", "feature dropped")
        check(ITunesSearchMerge.titleKey("Bésame Mucho - Remastered") == "besame mucho", "dash suffix dropped")
        check(ITunesSearchMerge.titleKey("(I Can't Get No) Satisfaction") == "i can t get no satisfaction",
              "a title that starts with brackets keeps them")
    }

    private func track(_ id: String, _ title: String, _ artist: String) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: id, title: title,
                   artistName: artist, albumName: nil, artworkURL: nil, previewURL: nil,
                   genre: nil, durationMillis: nil, externalURL: nil)
    }
}
