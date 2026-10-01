import Foundation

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
