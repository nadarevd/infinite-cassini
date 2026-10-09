import Foundation

enum MusicCatalogFactory {
    /// Returns the catalog for the given provider, falling back to the free
    /// preview catalog when a provider isn't usable yet.
    ///
    /// With `auth`, the preview catalog searches the Apple Music catalogue
    /// through Meadow's server first, and iTunes when that fails or nobody is
    /// signed in. Without it (the demo world, onboarding) it searches iTunes.
    @MainActor
    static func catalog(for kind: MusicProviderKind, auth: (any MeadowAuth)? = nil) -> MusicCatalog {
        let preview = ITunesCatalog(serverSearch: auth.map(serverSearch(through:)))
        switch kind {
        case .previewCatalog:
            return preview
        case .appleMusic:
            return AppleMusicCatalog(fallback: preview)
        case .spotify, .youtubeMusic:
            // Payloads are standardized — implementing these later means
            // writing one adapter, nothing else changes.
            return preview
        }
    }

    /// Weak, like the media store's upload closure: the catalog outlives no
    /// client, and must not keep a signed-out one alive.
    @MainActor
    private static func serverSearch(through auth: any MeadowAuth) -> ITunesCatalog.ServerSearch {
        { [weak auth] term, storefront in
            guard let auth else { throw AuthError.notSignedIn }
            return try await auth.searchCatalog(term, storefront: storefront)
        }
    }
}
