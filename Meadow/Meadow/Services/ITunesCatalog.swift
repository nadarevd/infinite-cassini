import Foundation

/// Free song search + 30s previews via the public iTunes Search API.
/// No API key, no OAuth, no entitlements — ideal for development before
/// enrolling in the Apple Developer Program. Artwork and previews are the
/// same assets Apple Music uses.
struct ITunesCatalog: MusicCatalog {
    /// A search of the Apple Music catalogue through Meadow's server: the term
    /// and the storefront in, songs out. See `BetterAuthClient.searchCatalog`.
    typealias ServerSearch = @Sendable (_ term: String, _ storefront: String) async throws -> [MusicTrack]

    var kind: MusicProviderKind { .previewCatalog }

    /// Asked before iTunes when set. Nil when signed out of the server or in
    /// the demo world, which have nobody to search as.
    var serverSearch: ServerSearch?

    /// Songs matching the query, in the device's storefront.
    ///
    /// Two fixes over a bare `search?term=`: the request names the storefront
    /// (without `country` the API answers from the US store, so songs that
    /// play here could be missing and US-only ones offered), and a query that
    /// names an artist also fetches that artist's own songs, because the plain
    /// song search buries them under features and covers (`ITunesSearchMerge`).
    func search(_ query: String, limit: Int = 20) async throws -> [MusicTrack] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let server = serverSearch.map { search in { @Sendable in try await search(trimmed, Self.storefront) } }
        return try await Self.serverFirst(server, limit: limit) {
            try await searchITunes(trimmed, limit: limit)
        }
    }

    /// The server's Apple Music answer when it has one, else `fallback`.
    ///
    /// Any failure falls back, not only a missing key: the endpoint answers
    /// 503 until the server has a MusicKit key, 401 for a refused session, and
    /// Apple rate-limits. An empty answer falls back too, because iTunes also
    /// tries the US store, so it can find what the local storefront lacks.
    ///
    /// The server gets `deadline` in total, not an idle timeout, so a hanging
    /// or trickling server costs a search seconds rather than minutes; a
    /// timeout or a 5xx then skips it for a while (`ServerSearchPause`).
    static func serverFirst(_ server: (@Sendable () async throws -> [MusicTrack])?, limit: Int,
                            deadline: Duration = serverDeadline, pause: ServerSearchPause = .shared,
                            fallback: () async throws -> [MusicTrack]) async throws -> [MusicTrack] {
        if let server, await pause.allows() {
            do {
                let found = try await within(deadline, server)
                if !found.isEmpty { return Array(found.prefix(limit)) }
            } catch {
                await pause.record(error)
            }
        }
        return try await fallback()
    }

    static let serverDeadline: Duration = .milliseconds(2500)

    /// `work`'s answer, or `ServerSearchPause.TimedOut` once `limit` passes.
    /// The loser is cancelled, which cancels its URLSession request too.
    private static func within<T: Sendable>(_ limit: Duration,
                                            _ work: @escaping @Sendable () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await work() }
            group.addTask {
                try await Task.sleep(for: limit)
                throw ServerSearchPause.TimedOut()
            }
            defer { group.cancelAll() }
            guard let first = try await group.next() else { throw ServerSearchPause.TimedOut() }
            return first
        }
    }

    private func searchITunes(_ trimmed: String, limit: Int) async throws -> [MusicTrack] {
        let local = Self.storefront
        do {
            let found = try await search(trimmed, limit: limit, in: local)
            if !found.isEmpty || local == Self.fallbackStorefront { return found }
        } catch where local != Self.fallbackStorefront {
            // A storefront the public API does not serve answers with an
            // error or with nothing; the US catalogue beats an empty sheet.
        }
        return try await search(trimmed, limit: limit, in: Self.fallbackStorefront)
    }

    private func search(_ term: String, limit: Int, in storefront: String) async throws -> [MusicTrack] {
        async let songs = Self.get("search", [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "country", value: storefront),
        ])
        // Best effort: the artist's songs only ever add to the plain search.
        async let artistSongs = try? artistSongs(named: term, limit: limit, in: storefront)
        let found = try await songs.results.compactMap { $0.asTrack() }
        return ITunesSearchMerge.merge(query: term, artistSongs: await artistSongs ?? [],
                                       searchResults: found, limit: limit)
    }

    /// The songs of the artist the term names, or nothing when it names none.
    private func artistSongs(named term: String, limit: Int, in storefront: String) async throws -> [MusicTrack] {
        let artists = try await Self.get("search", [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "musicArtist"),
            URLQueryItem(name: "limit", value: "1"),
            URLQueryItem(name: "country", value: storefront),
        ])
        guard let artist = artists.results.first, let artistID = artist.artistId,
              let name = artist.artistName,
              ITunesSearchMerge.queryNamesArtist(term, artistName: name) else { return [] }
        let songs = try await Self.get("lookup", [
            URLQueryItem(name: "id", value: String(artistID)),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "country", value: storefront),
        ])
        return songs.results.compactMap { $0.asTrack() }
    }

    private static func get(_ endpoint: String, _ query: [URLQueryItem]) async throws -> SearchResponse {
        var components = URLComponents(string: "https://itunes.apple.com/\(endpoint)")!
        components.queryItems = query
        let request = URLRequest(url: components.url!, timeoutInterval: chartTimeout)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw MusicCatalogError.badResponse
        }
        return try JSONDecoder().decode(SearchResponse.self, from: data)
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

        // The local storefront first, like `search`: without `country` the
        // API answers from the US store, which has no cover or preview for
        // songs released only elsewhere. The US store still backs it up.
        let local = Self.storefront
        let found: MusicTrack?
        if local == Self.fallbackStorefront {
            found = try await lookup(id, in: local)
        } else if let hit = try? await lookup(id, in: local) {
            found = hit
        } else {
            found = try await lookup(id, in: Self.fallbackStorefront)
        }
        guard let found else { return nil }
        await Self.lookups.store(found, for: id)
        return found
    }

    private func lookup(_ id: String, in storefront: String) async throws -> MusicTrack? {
        let decoded = try await Self.get("lookup", [
            URLQueryItem(name: "id", value: id),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "country", value: storefront),
        ])
        return decoded.results.lazy.compactMap { $0.asTrack() }.first { $0.providerTrackID == id }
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
        let artistId: Int?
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
