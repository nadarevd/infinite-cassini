import Foundation
import MusicKit

/// The live `MusicLibraryWriting`: the person's own Apple Music library.
///
/// Needs the MusicKit app service on the bundle id, an Apple Music
/// subscription with the cloud library on, and Media & Apple Music permission.
/// Any of those missing reads as `.unavailable`, which hides the feature.
struct AppleMusicLibrary: MusicLibraryWriting {
    func libraryAccess() async -> MusicLibraryAccess {
        switch MusicAuthorization.currentStatus {
        case .notDetermined:
            return .notDetermined
        case .authorized:
            // A subscription lookup that fails (offline at launch) hides the
            // action until the next check rather than offering one that fails.
            guard let subscription = try? await MusicSubscription.current else { return .unavailable }
            return subscription.canPlayCatalogContent && subscription.hasCloudLibraryEnabled
                ? .available
                : .unavailable
        default:
            return .unavailable
        }
    }

    func append(_ tracks: [MusicTrack], playlistID: String?, name: String) async throws -> PlaylistAppendResult {
        try await AppleMusicPlaylistExporter.authorize()
        let (songs, skipped) = try await catalogSongs(for: tracks)
        do {
            if var playlist = try await existingPlaylist(id: playlistID, name: name) {
                playlist = await labelled(playlist)
                let added = try await appendMissing(songs, to: playlist)
                return PlaylistAppendResult(playlistID: playlist.id.rawValue, playlistName: playlist.name,
                                            added: added, skipped: skipped)
            }
            let unique = AppleMusicPlaylistExporter.uniqued(songs)
            guard !unique.isEmpty else {
                return PlaylistAppendResult(playlistID: playlistID ?? "", playlistName: name,
                                            added: 0, skipped: skipped)
            }
            let created = try await MusicLibrary.shared.createPlaylist(
                name: name, description: Self.playlistDescription,
                authorDisplayName: Self.playlistAuthor, items: unique)
            return PlaylistAppendResult(playlistID: created.id.rawValue, playlistName: name,
                                        added: unique.count, skipped: skipped)
        } catch {
            throw MusicCatalogError.unavailable(
                "Apple Music didn't save that. Try again in a moment. (\(error.localizedDescription))")
        }
    }

    /// Apple Music has no way for an app to set a playlist's artwork (not in
    /// MusicKit's create or edit, nor the Apple Music API's library playlist
    /// endpoints), so the playlist tells itself apart from Shazam's and the
    /// rest with its author line and description instead.
    static let playlistAuthor = "Meadow"
    static let playlistDescription = "Songs you found in Meadow, planted by people in real places. Made by the Meadow app."
    /// What playlists made before the author line was set were described as.
    private static let legacyDescription = "Every song you collect in Meadow."

    /// Gives a playlist made by an older build the author line and the new
    /// description. Only when it still has the description Meadow wrote (or
    /// none), so a description somebody wrote themselves is never replaced.
    /// The name and id are untouched. Best effort: a failure changes nothing.
    private func labelled(_ playlist: Playlist) async -> Playlist {
        let current = playlist.standardDescription
        guard current == nil || current == Self.legacyDescription else { return playlist }
        return (try? await MusicLibrary.shared.edit(playlist, description: Self.playlistDescription,
                                                     authorDisplayName: Self.playlistAuthor)) ?? playlist
    }

    /// Looks each track up in the catalog. iTunes ids from the preview catalog
    /// are the same store ids, so older seeds resolve too.
    private func catalogSongs(for tracks: [MusicTrack]) async throws -> ([Song], Int) {
        var songs: [Song] = []
        var skipped = 0
        for track in tracks {
            let request = MusicCatalogResourceRequest<Song>(
                matching: \.id, equalTo: MusicItemID(track.providerTrackID))
            // A lookup that fails (offline, say) is not a song missing from
            // the catalog, and must not be reported as one.
            let response: MusicCatalogResourceResponse<Song>
            do {
                response = try await request.response()
            } catch {
                throw MusicCatalogError.unavailable(
                    "Couldn't reach Apple Music. Try again in a moment. (\(error.localizedDescription))")
            }
            if let song = response.items.first { songs.append(song) } else { skipped += 1 }
        }
        return (songs, skipped)
    }

    /// The remembered playlist, else one already named "My Meadow" (a
    /// reinstall, or a second phone), else nil and the caller creates it.
    private func existingPlaylist(id: String?, name: String) async throws -> Playlist? {
        if let id {
            var request = MusicLibraryRequest<Playlist>()
            request.filter(matching: \.id, equalTo: MusicItemID(id))
            if let found = try await request.response().items.first { return found }
        }
        var request = MusicLibraryRequest<Playlist>()
        request.filter(text: name)
        return try await request.response().items.first { $0.name == name }
    }

    /// Adds the songs the playlist does not already hold. A library entry's id
    /// is not the catalog id, so entries compare on catalog id and on ISRC,
    /// which also catches a song added by hand in the Music app.
    private func appendMissing(_ songs: [Song], to playlist: Playlist) async throws -> Int {
        let entries = try await playlist.with([.tracks]).tracks ?? []
        var present = Set(entries.map { $0.id.rawValue })
        var presentISRC = Set<String>()
        for case .song(let song) in entries {
            if let catalogID = song.playParameters.flatMap(AppleMusicPlaylistExporter.catalogID(of:)) {
                present.insert(catalogID)
            }
            if let isrc = song.isrc { presentISRC.insert(isrc) }
        }
        var added = 0
        for song in songs where !present.contains(song.id.rawValue) && !(song.isrc.map(presentISRC.contains) ?? false) {
            try await MusicLibrary.shared.add(song, to: playlist)
            present.insert(song.id.rawValue)
            if let isrc = song.isrc { presentISRC.insert(isrc) }
            added += 1
        }
        return added
    }
}

#if DEBUG
/// The demo world's library: always available, remembers in memory, never
/// touches Apple Music. Lets the feature be seen and driven on a simulator.
actor DemoMusicLibrary: MusicLibraryWriting {
    private var songs: Set<String> = []

    func libraryAccess() async -> MusicLibraryAccess { .available }

    func append(_ tracks: [MusicTrack], playlistID: String?, name: String) async throws -> PlaylistAppendResult {
        let fresh = Set(tracks.map(\.providerTrackID)).subtracting(songs)
        songs.formUnion(fresh)
        return PlaylistAppendResult(playlistID: playlistID ?? "demo-my-meadow", playlistName: name,
                                    added: fresh.count, skipped: 0)
    }
}
#endif
