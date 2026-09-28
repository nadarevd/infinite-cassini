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
