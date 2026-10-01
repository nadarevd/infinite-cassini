import Foundation

/// The music service a track (or the user's library) belongs to.
/// Meadow is provider-agnostic: every track is normalized into `MusicTrack`
/// regardless of where it came from, so switching providers is a one-line change.
enum MusicProviderKind: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Free catalog powered by the iTunes Search API. No account, no entitlements,
    /// real 30-second previews. The default while developing without a paid
    /// Apple Developer membership.
    case previewCatalog

    /// Apple Music via MusicKit. Requires a paid Apple Developer membership
    /// (MusicKit app service enabled) and an Apple Music subscription on device.
    case appleMusic

    /// Placeholder adapters — payloads are already standardized so these can be
    /// implemented without touching the rest of the app.
    case spotify
    case youtubeMusic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .previewCatalog: return "Preview Catalog (free)"
        case .appleMusic:     return "Apple Music"
        case .spotify:        return "Spotify"
        case .youtubeMusic:   return "YouTube Music"
        }
    }

    /// The catalog's name with no qualifier, for attribution beside results
    /// ("Popular songs · Apple Music"), where "(free)" would read as a price.
    var catalogName: String {
        switch self {
        case .previewCatalog: return "Preview Catalog"
        case .appleMusic:     return "Apple Music"
        case .spotify:        return "Spotify"
        case .youtubeMusic:   return "YouTube Music"
        }
    }

    var symbolName: String {
        switch self {
        case .previewCatalog: return "waveform.badge.magnifyingglass"
        case .appleMusic:     return "applelogo"
        case .spotify:        return "circle.grid.cross"
        case .youtubeMusic:   return "play.rectangle"
        }
    }

    var isAvailable: Bool {
        switch self {
        case .previewCatalog, .appleMusic: return true
        case .spotify, .youtubeMusic:      return false
        }
    }
}

extension MusicTrack {
    /// The Apple Music page for a catalogue track, rebuilt from its id.
    ///
    /// The seeds table keeps no link, so without this a seed loaded from the
    /// server had no way to the full song. iTunes preview clips are licensed on
    /// condition that they link back to the store, and both catalogues share
    /// Apple's song ids. `music.apple.com/song/<id>` redirects to the viewer's
    /// own storefront.
    static func storeURL(provider: String?, trackID: String) -> URL? {
        let kind = MusicProviderKind(rawValue: provider ?? "") ?? .previewCatalog
        guard kind == .previewCatalog || kind == .appleMusic,
              !trackID.isEmpty, trackID.allSatisfy(\.isNumber) else { return nil }
        return URL(string: "https://music.apple.com/song/\(trackID)")
    }
}

/// Provider-agnostic track payload. This is the *only* track shape the app
/// understands — every catalog adapter maps its native response into this.
struct MusicTrack: Identifiable, Codable, Hashable, Sendable {
    var provider: MusicProviderKind
    /// The track's identifier in its home catalog (e.g. iTunes trackId,
    /// Apple Music catalog ID, Spotify track ID).
    var providerTrackID: String

    var title: String
    var artistName: String
    var albumName: String?
    var artworkURL: URL?
    /// 30s audio preview, playable with AVPlayer without any subscription.
    var previewURL: URL?
    var genre: String?
    var durationMillis: Int?
    /// Universal link to open the song in its native app / web player.
    var externalURL: URL?

    var id: String { "\(provider.rawValue):\(providerTrackID)" }

    var durationFormatted: String? {
        guard let ms = durationMillis else { return nil }
        let seconds = ms / 1000
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
