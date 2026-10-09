import Foundation

/// A searchable song catalog. Adapters normalize their native payloads into
/// `MusicTrack`, keeping the rest of the app provider-agnostic.
protocol MusicCatalog: Sendable {
    var kind: MusicProviderKind { get }
    /// The catalog a search will actually answer from, for the words around
    /// the results before there are any. Results name their own provider.
    var answeringKind: MusicProviderKind { get }
    func search(_ query: String, limit: Int) async throws -> [MusicTrack]

    /// What this person has been listening to lately, if the catalog knows.
    ///
    /// Optional by design: only a catalog signed into an account can answer it,
    /// and a planting sheet that offers nothing is better than one that shows
    /// an error where a shortcut should be.
    func recentlyPlayed(limit: Int) async throws -> [MusicTrack]

    /// What is popular in this catalog's storefront right now.
    ///
    /// Offered when someone opens the planting sheet with nothing typed. It
    /// steers toward songs worth leaving for a stranger rather than back to
    /// songs this person already has, which is why the sheet never suggests
    /// their own garden. Optional like `recentlyPlayed`: a catalog with no
    /// chart returns nothing and the shelf is simply absent.
    func popularSongs(limit: Int) async throws -> [MusicTrack]
}

extension MusicCatalog {
    var answeringKind: MusicProviderKind { kind }
    func recentlyPlayed(limit: Int) async throws -> [MusicTrack] { [] }
    func popularSongs(limit: Int) async throws -> [MusicTrack] { [] }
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
