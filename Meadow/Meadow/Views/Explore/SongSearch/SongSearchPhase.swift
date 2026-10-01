import Foundation

/// What the song search sheet is showing below its search field.
///
/// One enum rather than a handful of flags, so the sheet cannot be "searching"
/// and "showing results" at once, and every state the design defines has
/// exactly one case.
enum SongSearchPhase: Equatable, Sendable {
    /// Nothing worth searching has been typed: the shelves show.
    case idle
    /// A query is in flight. Shown as skeleton rows.
    case searching
    /// The best match, promoted, and everything after it.
    case results(SongSearchResults)
    /// The catalog answered, with nothing.
    case noResults(query: String)
    /// The catalog could not answer. Carries the reason to show.
    case failed(message: String)
}

/// A non-empty result set, split the way the sheet lays it out.
struct SongSearchResults: Equatable, Sendable {
    var top: MusicTrack
    var others: [MusicTrack]

    /// Nil for an empty list, so a results phase is never empty.
    init?(_ tracks: [MusicTrack]) {
        guard let first = tracks.first else { return nil }
        top = first
        others = Array(tracks.dropFirst())
    }
}
