import Foundation

/// Turns the Music app's bare store id (and whatever title and artist it
/// gave) into a catalogue song with a cover, album and preview.
///
/// The system player's item often carries no artwork URL, and for a streamed
/// song can carry no title or artist at first. Each lookup is tried in turn,
/// the whole round retried briefly, and a song found by title and artist keeps
/// the store id it was asked for, so seed matching still works.
///
/// The lookups are passed in, so `NowPlayingResolverTests` checks the order
/// and the fallbacks without a network.
struct NowPlayingResolver: Sendable {
    typealias ByID = @Sendable (String) async throws -> MusicTrack?
    typealias Search = @Sendable (String) async throws -> [MusicTrack]

    /// By store id, in order: the free catalogue, then MusicKit's.
    var lookups: [ByID]
    var search: Search?
    /// The pauses before each retry. A lookup that failed on a flaky network
    /// a second ago often answers now.
    var retryDelays: [Duration] = [.seconds(1), .seconds(3)]

    /// The best catalogue copy of `storeID`, or nil when nothing answered.
    /// A copy without a cover is returned only if no round found one.
    func resolve(storeID: String, title: String, artist: String) async -> MusicTrack? {
        var fallback: MusicTrack?
        for attempt in 0...retryDelays.count {
            if attempt > 0 {
                try? await Task.sleep(for: retryDelays[attempt - 1])
                if Task.isCancelled { return fallback }
            }
            for lookup in lookups {
                guard let found = try? await lookup(storeID) else { continue }
                if found.artworkURL != nil { return found }
                fallback = fallback ?? found
            }
            // A song found by id names itself even when the item did not.
            let title = title.isEmpty ? fallback?.title ?? "" : title
            let artist = artist.isEmpty ? fallback?.artistName ?? "" : artist
            if let search, !title.isEmpty, !artist.isEmpty,
               let results = try? await search("\(title) \(artist)"),
               let match = Self.match(results, storeID: storeID, title: title, artist: artist) {
                return match
            }
        }
        return fallback
    }

    /// The search result that is this song: its own id first, else the same
    /// title and artist, carried over onto `storeID`.
    static func match(_ results: [MusicTrack], storeID: String, title: String, artist: String) -> MusicTrack? {
        if let exact = results.first(where: { $0.providerTrackID == storeID && $0.artworkURL != nil }) {
            return exact
        }
        guard var same = results.first(where: {
            $0.artworkURL != nil && normalized($0.title) == normalized(title)
                && normalized($0.artistName) == normalized(artist)
        }) else { return nil }
        same.provider = .previewCatalog
        same.providerTrackID = storeID
        same.externalURL = MusicTrack.storeURL(provider: nil, trackID: storeID)
        return same
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber }
    }
}
