import Foundation

/// Free song search + 30s previews via the public iTunes Search API.
/// No API key, no OAuth, no entitlements — ideal for development before
/// enrolling in the Apple Developer Program. Artwork and previews are the
/// same assets Apple Music uses.
struct ITunesCatalog: MusicCatalog {
    var kind: MusicProviderKind { .previewCatalog }

    func search(_ query: String, limit: Int = 20) async throws -> [MusicTrack] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "term", value: trimmed),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: String(limit)),
        ]

        let (data, response) = try await URLSession.shared.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw MusicCatalogError.badResponse
        }

        let decoded = try JSONDecoder().decode(SearchResponse.self, from: data)
        return decoded.results.compactMap { $0.asTrack() }
    }

    /// One song by its catalogue id, or nil if the store has no such song.
    ///
    /// This is how a song playing in the Music app gets its cover, preview and
    /// store link: the system player hands over a bare store id, and Apple
    /// Music store ids are iTunes track ids. Cached per id for the life of the
    /// process, because the now-playing item is re-read on every notification
    /// and every return to the foreground, and it is nearly always the same song.
    func lookup(id: String) async throws -> MusicTrack? {
        if let hit = await Self.lookups.value(for: id) { return hit }

        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [
            URLQueryItem(name: "id", value: id),
            URLQueryItem(name: "entity", value: "song"),
        ]

        let (data, response) = try await URLSession.shared.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw MusicCatalogError.badResponse
        }

        let decoded = try JSONDecoder().decode(SearchResponse.self, from: data)
        guard let track = decoded.results.lazy.compactMap({ $0.asTrack() })
            .first(where: { $0.providerTrackID == id }) else { return nil }
        await Self.lookups.store(track, for: id)
        return track
    }

    /// The storefront's most-played songs, in chart order.
    ///
    /// Two requests, because neither endpoint has everything: Apple's public
    /// marketing feed knows the chart but carries no preview, and the lookup
    /// endpoint has previews but no chart. One batched lookup turns the chart's
    /// ids into playable tracks; songs the lookup cannot resolve are dropped
    /// rather than shown without a preview.
    func popularSongs(limit: Int = 12) async throws -> [MusicTrack] {
        let local = Self.storefront
        // A regional chart is sometimes simply down on Apple's side while the
        // others answer. Falling back to the US chart keeps the shelf, which is
        // better than an empty sheet for a reason the person cannot fix.
        do {
            return try await popularSongs(in: local, limit: limit)
        } catch where local != Self.fallbackStorefront {
            return try await popularSongs(in: Self.fallbackStorefront, limit: limit)
        }
    }

    private func popularSongs(in storefront: String, limit: Int) async throws -> [MusicTrack] {
        let chartURL = URL(string: "https://rss.marketingtools.apple.com/api/v2/\(storefront)/music/most-played/\(limit)/songs.json")!
        let chart: ChartResponse = try await Self.fetch(chartURL)
        let ids = chart.feed.results.map(\.id)
        guard !ids.isEmpty else { return [] }

        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [
            URLQueryItem(name: "id", value: ids.joined(separator: ",")),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "country", value: storefront),
        ]
        let lookup: SearchResponse = try await Self.fetch(components.url!)
        let byID = Dictionary(lookup.results.compactMap { $0.asTrack() }.map { ($0.providerTrackID, $0) },
                              uniquingKeysWith: { first, _ in first })
        return ids.compactMap { byID[$0] }
    }

    /// The App Store region for chart requests, from the device's region.
    private static var storefront: String {
        (Locale.current.region?.identifier ?? "US").lowercased()
    }

    private static let fallbackStorefront = "us"

    /// Charts are a shelf, not the search: a slow feed gives up in seconds
    /// rather than holding the sheet empty for URLSession's default minute.
    private static let chartTimeout: TimeInterval = 10

    private static func fetch<T: Decodable>(_ url: URL) async throws -> T {
        let request = URLRequest(url: url, timeoutInterval: chartTimeout)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw MusicCatalogError.badResponse
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// Shared by every copy of the catalogue: it is a value type, and callers
    /// make a fresh one freely.
    private static let lookups = LookupCache()

    private actor LookupCache {
        private var tracks: [String: MusicTrack] = [:]
        func value(for id: String) -> MusicTrack? { tracks[id] }
        func store(_ track: MusicTrack, for id: String) { tracks[id] = track }
    }

    // MARK: - iTunes payloads

    private struct SearchResponse: Decodable {
        let results: [Item]
    }

    /// Apple's marketing chart feed: just enough to know which songs, in order.
    private struct ChartResponse: Decodable {
        struct Feed: Decodable { let results: [Entry] }
        struct Entry: Decodable { let id: String }
        let feed: Feed
    }

    private struct Item: Decodable {
        let trackId: Int?
        let trackName: String?
        let artistName: String?
        let collectionName: String?
        let artworkUrl100: String?
        let previewUrl: String?
        let primaryGenreName: String?
        let trackTimeMillis: Int?
        let trackViewUrl: String?

        func asTrack() -> MusicTrack? {
            guard let trackId, let trackName, let artistName else { return nil }
            return MusicTrack(
                provider: .previewCatalog,
                providerTrackID: String(trackId),
                title: trackName,
                artistName: artistName,
                albumName: collectionName,
                artworkURL: artworkUrl100.flatMap { URL(string: $0.replacingOccurrences(of: "100x100", with: "300x300")) },
                previewURL: previewUrl.flatMap(URL.init(string:)),
                genre: primaryGenreName,
                durationMillis: trackTimeMillis,
                externalURL: trackViewUrl.flatMap(URL.init(string:))
            )
        }
    }
}
