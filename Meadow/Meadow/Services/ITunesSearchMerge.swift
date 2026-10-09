import Foundation

/// The rules that turn the iTunes Search API's answers into one result list.
///
/// The API's song search ranks badly for an artist's own name: "Tyler, the
/// Creator" returns features, covers and karaoke first, and not one of his
/// best-known songs appears even in the first 50 results. So when a query
/// names an artist, the catalog also asks for that artist's own songs, and
/// these rules decide whether the query really is that artist and how the two
/// lists combine. Pure, so they can be checked without a network.
enum ITunesSearchMerge {
    /// Folds a query or an artist name to a comparable key: case, accents,
    /// punctuation and a leading "the" do not count, so "tyler the creator",
    /// "Tyler, The Creator" and "TYLER THE CREATOR!" are all one name.
    static func artistKey(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX"))
        let words = folded
            .replacingOccurrences(of: "&", with: " and ")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let trimmed = words.first == "the" && words.count > 1 ? Array(words.dropFirst()) : words
        return trimmed.joined(separator: " ")
    }

    /// Whether the query asks for this artist, rather than merely sharing a word.
    static func queryNamesArtist(_ query: String, artistName: String) -> Bool {
        let key = artistKey(query)
        return !key.isEmpty && key == artistKey(artistName)
    }

    /// The artist's own songs first, then the plain search, without repeats.
    ///
    /// Only when the query is not also a song title: "Blinding Lights",
    /// "Despacito" and "Bésame mucho" are each an artist's name too, and
    /// boosting those artists pushed the song everyone meant out of the list.
    /// So when a plain-search song by someone else carries the query as its
    /// title, the plain search keeps its order and the artist's songs follow.
    /// Within the artist's songs, those credited to the artist alone come
    /// before features ("Queen" before "Five & Queen").
    ///
    /// iTunes lists the same recording once per album it appears on, so a
    /// repeat is the same title by the same artist, not just the same id.
    static func merge(query: String, artistSongs: [MusicTrack], searchResults: [MusicTrack],
                      limit: Int) -> [MusicTrack] {
        let key = artistKey(query)
        let isSongTitle = searchResults.contains {
            titleKey($0.title) == key && artistKey($0.artistName) != key
        }
        let ownFirst = artistSongs.filter { artistKey($0.artistName) == key }
            + artistSongs.filter { artistKey($0.artistName) != key }
        var seenIDs = Set<String>()
        var seenSongs = Set<String>()
        var merged: [MusicTrack] = []
        for track in isSongTitle ? searchResults + ownFirst : ownFirst + searchResults {
            let song = artistKey(track.title) + "|" + artistKey(track.artistName)
            guard seenIDs.insert(track.providerTrackID).inserted,
                  seenSongs.insert(song).inserted else { continue }
            merged.append(track)
            if merged.count == limit { break }
        }
        return merged
    }

    /// A title folded like `artistKey`, without what follows the song's own
    /// name: "(feat. Daddy Yankee)", "[Remastered]", " - Radio Edit".
    static func titleKey(_ title: String) -> String {
        let name = title.components(separatedBy: " - ").first ?? title
        let bare = name.replacingOccurrences(of: #"\s*[(\[].*$"#, with: "", options: .regularExpression)
        return artistKey(bare.isEmpty ? name : bare)
    }
}
