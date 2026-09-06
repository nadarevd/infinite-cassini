import Foundation

/// A searchable song catalog. Adapters normalize their native payloads into
/// `MusicTrack`, keeping the rest of the app provider-agnostic.
protocol MusicCatalog: Sendable {
    var kind: MusicProviderKind { get }
    func search(_ query: String, limit: Int) async throws -> [MusicTrack]

    /// What this person has been listening to lately, if the catalog knows.
    ///
    /// Optional by design: only a catalog signed into an account can answer it,
    /// and a planting sheet that offers nothing is better than one that shows
    /// an error where a shortcut should be.
    func recentlyPlayed(limit: Int) async throws -> [MusicTrack]
}

extension MusicCatalog {
    func recentlyPlayed(limit: Int) async throws -> [MusicTrack] { [] }
}

enum MusicCatalogError: LocalizedError {
    case badResponse
    case notAuthorized(String)
    case unavailable(String)

    var errorDescription: String? {
        switch self {
        case .badResponse:
            return "The music catalog returned an unexpected response."
        case .notAuthorized(let detail):
            return "Not authorized: \(detail)"
        case .unavailable(let detail):
            return detail
        }
    }
}

enum MusicCatalogFactory {
    /// Returns the catalog for the given provider, falling back to the free
    /// preview catalog when a provider isn't usable yet.
    static func catalog(for kind: MusicProviderKind) -> MusicCatalog {
        switch kind {
        case .previewCatalog:
            return ITunesCatalog()
        case .appleMusic:
            return AppleMusicCatalog()
        case .spotify, .youtubeMusic:
            // Payloads are standardized — implementing these later means
            // writing one adapter, nothing else changes.
            return ITunesCatalog()
        }
    }
}
