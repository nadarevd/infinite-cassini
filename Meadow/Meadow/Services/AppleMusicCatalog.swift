import Foundation
import MusicKit

/// Apple Music adapter, built on MusicKit.
///
/// ⚠️ Dormant until you enroll in the Apple Developer Program:
/// MusicKit requests need the "MusicKit" app service enabled for your bundle ID
/// in the developer portal (paid membership), plus an Apple Music subscription
/// on the device. The code is complete — once enrolled, flip the provider to
/// Apple Music in Settings and it works. Until then requests fail gracefully
/// and the app steers users to the free preview catalog.
struct AppleMusicCatalog: MusicCatalog {
    var kind: MusicProviderKind { .appleMusic }

    func search(_ query: String, limit: Int = 20) async throws -> [MusicTrack] {
        let status = await MusicAuthorization.request()
        guard status == .authorized else {
            throw MusicCatalogError.notAuthorized(
                "Apple Music access was not granted. Check Settings → Privacy → Media & Apple Music.")
        }

        var request = MusicCatalogSearchRequest(term: query, types: [Song.self])
        request.limit = limit

        do {
            let response = try await request.response()
            return response.songs.map { $0.asTrack() }
        } catch {
            throw MusicCatalogError.unavailable(
                "Apple Music request failed — MusicKit needs a paid developer membership with the MusicKit service enabled for this bundle ID. (\(error.localizedDescription))")
        }
    }
}

extension Song {
    func asTrack() -> MusicTrack {
        MusicTrack(
            provider: .appleMusic,
            providerTrackID: id.rawValue,
            title: title,
            artistName: artistName,
            albumName: albumTitle,
            artworkURL: artwork?.url(width: 300, height: 300),
            previewURL: previewAssets?.first?.url,
            genre: genreNames.first,
            durationMillis: duration.map { Int($0 * 1000) },
            externalURL: url
        )
    }
}

// MARK: - Playlist export

/// Exports collected seeds into an Apple Music library playlist.
/// iTunes Search IDs and Apple Music catalog song IDs share the same store
/// identifiers, so seeds collected with the free preview catalog export too.
enum AppleMusicPlaylistExporter {
    struct ExportSummary {
        var playlistName: String
        var added: Int
        var skipped: Int
    }

    static func export(tracks: [MusicTrack], playlistName: String) async throws -> ExportSummary {
        let status = await MusicAuthorization.request()
        guard status == .authorized else {
            throw MusicCatalogError.notAuthorized("Apple Music access was not granted.")
        }

        var songs: [Song] = []
        var skipped = 0
        for track in tracks {
            let request = MusicCatalogResourceRequest<Song>(
                matching: \.id, equalTo: MusicItemID(track.providerTrackID))
            if let song = try? await request.response().items.first {
                songs.append(song)
            } else {
                skipped += 1
            }
        }

        guard !songs.isEmpty else {
            throw MusicCatalogError.unavailable("None of the selected seeds could be matched in the Apple Music catalog.")
        }

        _ = try await MusicLibrary.shared.createPlaylist(
            name: playlistName,
            description: "Songs you collected while wandering, planted by real people. — Meadow",
            items: songs
        )
        return ExportSummary(playlistName: playlistName, added: songs.count, skipped: skipped)
    }
}
