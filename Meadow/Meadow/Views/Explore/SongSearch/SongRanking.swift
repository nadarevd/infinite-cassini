import Foundation

/// Orders search results by the genres someone has said they care about.
///
/// A pure value so the rule can be checked without a catalog or a view. The
/// sort is stable: within a genre, and among songs whose genre is not ranked
/// at all, the catalog's own relevance order is kept, because that order is
/// the catalog's answer to the query and a preference should only nudge it.
struct SongRanking: Sendable {
    /// Genre names, most preferred first. Empty means "keep catalog order".
    var genrePriorities: [String]

    func rank(_ tracks: [MusicTrack]) -> [MusicTrack] {
        guard !genrePriorities.isEmpty else { return tracks }
        return tracks.enumerated()
            .sorted { lhs, rhs in
                let left = priority(of: lhs.element), right = priority(of: rhs.element)
                return left == right ? lhs.offset < rhs.offset : left < right
            }
            .map(\.element)
    }

    private func priority(of track: MusicTrack) -> Int {
        track.genre.flatMap { genrePriorities.firstIndex(of: $0) } ?? .max
    }
}
