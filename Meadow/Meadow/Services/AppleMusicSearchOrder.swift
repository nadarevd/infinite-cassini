import Foundation

/// How an Apple Music listener's search results are put together. Pure, so
/// it can be checked without MusicKit.
enum AppleMusicSearchOrder {
    /// Library songs first, because a song someone owns is the one they most
    /// likely mean, then the catalogue, without repeats and up to `limit`.
    /// Nil when both are empty, which is the preview catalogue's cue to answer.
    static func merge(library: [MusicTrack], catalog: [MusicTrack], limit: Int) -> [MusicTrack]? {
        var seen = Set<String>()
        let merged = (library + catalog).filter { seen.insert($0.id).inserted }.prefix(limit)
        return merged.isEmpty ? nil : Array(merged)
    }
}
