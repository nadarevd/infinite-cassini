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
