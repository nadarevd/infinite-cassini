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

    /// Where a search goes when MusicKit cannot answer.
    var fallback = ITunesCatalog()

    /// Without permission every search is the fallback's, so the sheet must
    /// not say "Search Apple Music". Not yet asked still means Apple Music:
    /// the first search asks.
    var answeringKind: MusicProviderKind {
        Self.answeringKind(for: MusicAuthorization.currentStatus, fallback: fallback.kind)
    }

    static func answeringKind(for status: MusicAuthorization.Status,
                              fallback: MusicProviderKind) -> MusicProviderKind {
        switch status {
        case .authorized, .notDetermined: return .appleMusic
        case .denied, .restricted: return fallback
        @unknown default: return fallback
        }
    }

    /// The listener's library first, then the Apple Music catalogue, then
    /// the free preview catalogue when neither answers: no permission, or a
    /// build without the MusicKit service, should still find songs.
    func search(_ query: String, limit: Int = 20) async throws -> [MusicTrack] {
        if await MusicAuthorization.request() == .authorized {
            async let library = try? librarySongs(matching: query, limit: limit)
            async let catalog = try? catalogSongs(matching: query, limit: limit)
            if let merged = AppleMusicSearchOrder.merge(library: await library ?? [],
                                                        catalog: await catalog ?? [], limit: limit) {
                return merged
            }
        }
        return try await fallback.search(query, limit: limit)
    }

    private func catalogSongs(matching query: String, limit: Int) async throws -> [MusicTrack] {
        var request = MusicCatalogSearchRequest(term: query, types: [Song.self])
        request.limit = limit
        return try await request.response().songs.map { $0.asTrack() }
    }

    /// Library matches as their catalogue songs, in library order.
    private func librarySongs(matching query: String, limit: Int) async throws -> [MusicTrack] {
        var request = MusicLibrarySearchRequest(term: query, types: [Song.self])
        request.limit = limit
        return try await Self.catalogTracks(for: request.response().songs)
    }

    /// `songs` as catalogue songs, in the same order. A library song's own `i.`
    /// id cannot be planted or saved as a favourite, and its artwork is
    /// `musicKit://`, so one batched catalogue request swaps in the store id,
    /// the https artwork and the preview. Songs with no catalogue entry
    /// (imported files) are left out.
    private static func catalogTracks(for songs: some Sequence<Song>) async throws -> [MusicTrack] {
        let ids = songs.compactMap(catalogID(of:))
        guard !ids.isEmpty else { return [] }
        let found = try await MusicCatalogResourceRequest<Song>(matching: \.id, memberOf: ids).response().items
        let byID = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ids.compactMap { byID[$0]?.asTrack() }
    }

    /// A catalogue song is its own id; a library song names its catalogue
    /// entry in its play parameters, if it has one.
    private static func catalogID(of song: Song) -> MusicItemID? {
        if MusicTrack.isStoreID(song.id.rawValue) { return song.id }
        return song.playParameters.flatMap(AppleMusicPlaylistExporter.catalogID(of:)).map { MusicItemID($0) }
    }

    /// One catalogue song by its store id, as a preview-catalogue track (the
    /// ids are shared), or nil without permission or a MusicKit service.
    static func catalogSong(id: String) async throws -> MusicTrack? {
        guard MusicAuthorization.currentStatus == .authorized, MusicTrack.isStoreID(id) else { return nil }
        let request = MusicCatalogResourceRequest<Song>(matching: \.id, equalTo: MusicItemID(id))
        guard var track = try await request.response().items.first?.asTrack() else { return nil }
        track.provider = .previewCatalog
        track.providerTrackID = id
        return track
    }

    /// The songs most recently played on this account.
    ///
    /// Returns nothing rather than throwing when Apple Music is not authorized:
    /// this feeds a shortcut above a search field, and a shortcut that isn't
    /// available should simply be absent.
    func recentlyPlayed(limit: Int = 10) async throws -> [MusicTrack] {
        guard MusicAuthorization.currentStatus == .authorized else { return [] }
        var request = MusicRecentlyPlayedRequest<Song>()
        request.limit = limit
        // Library-only plays would offer songs that cannot be saved.
        return try await Self.catalogTracks(for: request.response().items)
    }

    /// The storefront's top songs chart.
    ///
    /// Empty rather than throwing when Apple Music is not authorized, for the
    /// same reason as `recentlyPlayed`: it is a shelf, not a feature that can fail.
    func popularSongs(limit: Int = 12) async throws -> [MusicTrack] {
        guard MusicAuthorization.currentStatus == .authorized else { return [] }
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
            // Library songs carry `musicKit://` artwork, which only MusicKit
            // can draw and the server refuses; nil keeps them plantable.
            artworkURL: MusicTrack.appleMediaURL(artwork?.url(width: 300, height: 300)),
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

    static func authorize() async throws {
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
                "Couldn't read your Apple Music playlists. MusicKit needs a paid developer membership with the MusicKit service enabled for this bundle ID. (\(error.localizedDescription))")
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
                    description: "Songs you collected while wandering, planted by real people. From Meadow.",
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
                "Apple Music rejected the write. MusicKit needs a paid developer membership with the MusicKit service enabled. (\(error.localizedDescription))")
        }

        return ExportSummary(playlistName: destination.displayName, added: songs.count, skipped: skipped)
    }

    /// What the Garden's one-tap export did.
    struct DayExport: Equatable {
        enum Result: Equatable { case created, updated, alreadyUpToDate }
        var playlistName: String
        var result: Result
        var added: Int
        var skipped: Int
    }

    /// A song as the "which are new" decision sees it.
    struct SongKey: Equatable {
        var id: String
        var isrc: String?
    }

    /// The songs not yet in a playlist, first-seen order, repeats dropped.
    /// A library entry's id is not the catalog id, so presence is judged on
    /// catalog id and on ISRC (which also catches a song added by hand), the
    /// same rule `AppleMusicLibrary` uses for "My Meadow". Pure, so it is tested.
    static func missing(_ songs: [SongKey], presentIDs: Set<String>, presentISRCs: Set<String>) -> [SongKey] {
        var ids = presentIDs, isrcs = presentISRCs
        var result: [SongKey] = []
        for song in songs {
            guard !ids.contains(song.id), !(song.isrc.map(isrcs.contains) ?? false) else { continue }
            ids.insert(song.id)
            if let isrc = song.isrc { isrcs.insert(isrc) }
            result.append(song)
        }
        return result
    }

    /// Files the tracks in the library playlist called `name`, creating it
    /// only when none exists. Tapping Export twice in a day used to make a
    /// second playlist of the same name holding every song again. With
    /// several of that name the first returned is used.
    static func exportToNamedPlaylist(tracks: [MusicTrack], name: String) async throws -> DayExport {
        try await authorize()
        var songs: [Song] = []
        var skipped = 0
        for track in tracks {
            let request = MusicCatalogResourceRequest<Song>(
                matching: \.id, equalTo: MusicItemID(track.providerTrackID))
            if let song = try? await request.response().items.first { songs.append(song) } else { skipped += 1 }
        }
        guard !songs.isEmpty else {
            throw MusicCatalogError.unavailable("None of the selected seeds could be matched in the Apple Music catalog.")
        }
        do {
            var lookup = MusicLibraryRequest<Playlist>()
            lookup.filter(text: name)
            let existing = try await lookup.response().items.first { $0.name == name }
            guard let existing else {
                _ = try await MusicLibrary.shared.createPlaylist(
                    name: name,
                    description: "Songs you collected while wandering, planted by real people. From Meadow.",
                    items: uniqued(songs))
                return DayExport(playlistName: name, result: .created, added: uniqued(songs).count, skipped: skipped)
            }
            let entries = try await existing.with([.tracks]).tracks ?? []
            var presentIDs = Set(entries.map { $0.id.rawValue })
            var presentISRCs = Set<String>()
            for case .song(let song) in entries {
                if let catalogID = song.playParameters.flatMap(catalogID(of:)) { presentIDs.insert(catalogID) }
                if let isrc = song.isrc { presentISRCs.insert(isrc) }
            }
            let fresh = Set(missing(songs.map { SongKey(id: $0.id.rawValue, isrc: $0.isrc) },
                                    presentIDs: presentIDs, presentISRCs: presentISRCs).map(\.id))
            var added = 0
            for song in uniqued(songs) where fresh.contains(song.id.rawValue) {
                try await MusicLibrary.shared.add(song, to: existing)
                added += 1
            }
            return DayExport(playlistName: name, result: added == 0 ? .alreadyUpToDate : .updated,
                             added: added, skipped: skipped)
        } catch let error as MusicCatalogError {
            throw error
        } catch {
            throw MusicCatalogError.unavailable(
                "Apple Music rejected the write. MusicKit needs a paid developer membership with the MusicKit service enabled. (\(error.localizedDescription))")
        }
    }

    /// Songs in first-seen order with repeats removed: collecting the same
    /// song twice is two finds but one playlist entry.
    static func uniqued(_ songs: [Song]) -> [Song] {
        var seen = Set<MusicItemID>()
        return songs.filter { seen.insert($0.id).inserted }
    }

    /// The catalog id inside a library song's play parameters, which MusicKit
    /// exposes only through its encoded form.
    static func catalogID(of parameters: PlayParameters) -> String? {
        guard let data = try? JSONEncoder().encode(parameters),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return (object["catalogId"] as? String) ?? (object["purchasedId"] as? String)
    }
}
