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

    /// The songs most recently played on this account.
    ///
    /// Returns nothing rather than throwing when Apple Music is not authorized:
    /// this feeds a shortcut above a search field, and a shortcut that isn't
    /// available should simply be absent.
    func recentlyPlayed(limit: Int = 10) async throws -> [MusicTrack] {
        guard await MusicAuthorization.currentStatus == .authorized else { return [] }
        var request = MusicRecentlyPlayedRequest<Song>()
        request.limit = limit
        let response = try await request.response()
        return response.items.map { $0.asTrack() }
    }

    /// The storefront's top songs chart.
    ///
    /// Empty rather than throwing when Apple Music is not authorized, for the
    /// same reason as `recentlyPlayed`: it is a shelf, not a feature that can fail.
    func popularSongs(limit: Int = 12) async throws -> [MusicTrack] {
        guard await MusicAuthorization.currentStatus == .authorized else { return [] }
        var request = MusicCatalogChartsRequest(kinds: [.mostPlayed], types: [Song.self])
        request.limit = limit
        let response = try await request.response()
        return response.songCharts.first?.items.map { $0.asTrack() } ?? []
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

    /// A library playlist the user can append to.
    struct PlaylistSummary: Identifiable, Hashable {
        var id: String
        var name: String
        var trackCount: Int?
    }

    /// Where the import lands.
    enum Destination: Hashable {
        case newPlaylist(name: String)
        case existing(PlaylistSummary)

        var displayName: String {
            switch self {
            case .newPlaylist(let name):  return name
            case .existing(let playlist): return playlist.name
            }
        }
    }

    private static func authorize() async throws {
        let status = await MusicAuthorization.request()
        guard status == .authorized else {
            throw MusicCatalogError.notAuthorized(
                "Apple Music access was not granted. Check Settings → Privacy → Media & Apple Music.")
        }
    }

    /// The user's editable library playlists, for the destination picker.
    static func libraryPlaylists() async throws -> [PlaylistSummary] {
        try await authorize()
        do {
            var request = MusicLibraryRequest<Playlist>()
            // `libraryAddedDate` is the only date MusicLibraryRequest can sort
            // playlists by; there is no editability flag to filter on, but a
            // library request only ever returns the user's own playlists.
            request.sort(by: \.libraryAddedDate, ascending: false)
            let response = try await request.response()
            return response.items
                .map { PlaylistSummary(id: $0.id.rawValue, name: $0.name, trackCount: $0.tracks?.count) }
        } catch {
            throw MusicCatalogError.unavailable(
                "Couldn't read your Apple Music playlists — MusicKit needs a paid developer membership with the MusicKit service enabled for this bundle ID. (\(error.localizedDescription))")
        }
    }

    /// Resolves tracks in the Apple Music catalog and files them at `destination`.
    static func export(tracks: [MusicTrack], to destination: Destination) async throws -> ExportSummary {
        try await authorize()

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

        do {
            switch destination {
            case .newPlaylist(let name):
                _ = try await MusicLibrary.shared.createPlaylist(
                    name: name,
                    description: "Songs you collected while wandering, planted by real people. — Meadow",
                    items: songs)

            case .existing(let summary):
                var request = MusicLibraryRequest<Playlist>()
                request.filter(matching: \.id, equalTo: MusicItemID(summary.id))
                guard let playlist = try await request.response().items.first else {
                    throw MusicCatalogError.unavailable("That playlist no longer exists.")
                }
                for song in songs {
                    try await MusicLibrary.shared.add(song, to: playlist)
                }
            }
        } catch let error as MusicCatalogError {
            throw error
        } catch {
            throw MusicCatalogError.unavailable(
                "Apple Music rejected the write — MusicKit needs a paid developer membership with the MusicKit service enabled. (\(error.localizedDescription))")
        }

        return ExportSummary(playlistName: destination.displayName, added: songs.count, skipped: skipped)
    }

    /// Appends to the rolling "Meadow Finds" playlist, creating it when
    /// `playlistID` is nil or no longer names a library playlist.
    ///
    /// Songs already in the playlist are left out, read from the playlist's
    /// own entries rather than from a local record, so a song added by hand
    /// in the Music app counts too. Returns the playlist's id for the caller
    /// to remember. Finds that are all duplicates are a success that added
    /// nothing, not an error, so the caller's marker still moves.
    static func appendToBuffer(tracks: [MusicTrack],
                               playlistID: String?,
                               name: String) async throws -> (summary: ExportSummary, playlistID: String) {
        try await authorize()

        var songs: [Song] = []
        var skipped = 0
        for track in tracks {
            let request = MusicCatalogResourceRequest<Song>(
                matching: \.id, equalTo: MusicItemID(track.providerTrackID))
            // A lookup that fails (offline, say) is not a song missing from
            // the catalog. Counting it as skipped reported "Added 0" and
            // moved the caller's marker past finds that were never added.
            let response: MusicCatalogResourceResponse<Song>
            do {
                response = try await request.response()
            } catch {
                throw MusicCatalogError.unavailable(
                    "Couldn't reach Apple Music. Your finds will be added next time. (\(error.localizedDescription))")
            }
            if let song = response.items.first {
                songs.append(song)
            } else {
                skipped += 1
            }
        }

        do {
            var existing: Playlist?
            if let playlistID {
                var request = MusicLibraryRequest<Playlist>()
                request.filter(matching: \.id, equalTo: MusicItemID(playlistID))
                existing = try await request.response().items.first
            }

            guard let playlist = existing else {
                guard !songs.isEmpty else {
                    throw MusicCatalogError.unavailable("None of the new finds could be matched in the Apple Music catalog.")
                }
                let created = try await MusicLibrary.shared.createPlaylist(
                    name: name,
                    description: "Every song you collect in Meadow, added as you find them.",
                    items: uniqued(songs))
                return (ExportSummary(playlistName: name, added: uniqued(songs).count, skipped: skipped),
                        created.id.rawValue)
            }

            // A library entry's id is not the catalog id, so compare on the
            // catalog id where the entry carries one and on ISRC otherwise.
            let entries = try await playlist.with([.tracks]).tracks ?? []
            var present = Set(entries.map { $0.id.rawValue })
            var presentISRC = Set<String>()
            for entry in entries {
                if case .song(let song) = entry {
                    if let catalogID = song.playParameters.flatMap(catalogID(of:)) { present.insert(catalogID) }
                    if let isrc = song.isrc { presentISRC.insert(isrc) }
                }
            }

            var added = 0
            for song in songs {
                if present.contains(song.id.rawValue) { continue }
                if let isrc = song.isrc, presentISRC.contains(isrc) { continue }
                try await MusicLibrary.shared.add(song, to: playlist)
                present.insert(song.id.rawValue)
                if let isrc = song.isrc { presentISRC.insert(isrc) }
                added += 1
            }
            return (ExportSummary(playlistName: playlist.name, added: added, skipped: skipped),
                    playlist.id.rawValue)
        } catch let error as MusicCatalogError {
            throw error
        } catch {
            throw MusicCatalogError.unavailable(
                "Apple Music rejected the write — MusicKit needs a paid developer membership with the MusicKit service enabled. (\(error.localizedDescription))")
        }
    }

    /// Songs in first-seen order with repeats removed: collecting the same
    /// song twice is two finds but one playlist entry.
    private static func uniqued(_ songs: [Song]) -> [Song] {
        var seen = Set<MusicItemID>()
        return songs.filter { seen.insert($0.id).inserted }
    }

    /// The catalog id inside a library song's play parameters, which MusicKit
    /// exposes only through its encoded form.
    private static func catalogID(of parameters: PlayParameters) -> String? {
        guard let data = try? JSONEncoder().encode(parameters),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return (object["catalogId"] as? String) ?? (object["purchasedId"] as? String)
    }
}
