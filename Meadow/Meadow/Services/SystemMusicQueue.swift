import Foundation
import MusicKit

/// The live `MusicQueueing`: the Music app's own player, through MusicKit.
///
/// Needs the MusicKit app service, Media & Apple Music permission and an
/// Apple Music subscription. Any of those missing reads as `.unavailable`,
/// which hides the action.
struct SystemMusicQueue: MusicQueueing {
    func queueAccess() async -> MusicLibraryAccess {
        switch MusicAuthorization.currentStatus {
        case .notDetermined:
            return .notDetermined
        case .authorized:
            guard let subscription = try? await MusicSubscription.current else { return .unavailable }
            return subscription.canPlayCatalogContent ? .available : .unavailable
        default:
            return .unavailable
        }
    }

    func enqueue(catalogID: String) async throws -> MusicQueuePlacement {
        try await AppleMusicPlaylistExporter.authorize()
        let request = MusicCatalogResourceRequest<Song>(matching: \.id, equalTo: MusicItemID(catalogID))
        let response: MusicCatalogResourceResponse<Song>
        do {
            response = try await request.response()
        } catch {
            throw MusicCatalogError.unavailable("Couldn't reach Apple Music. Try again in a moment.")
        }
        guard let song = response.items.first else { throw MusicQueueNotInCatalog() }
        return try await Self.insert(song)
    }

    @MainActor
    private static func insert(_ song: Song) async throws -> MusicQueuePlacement {
        let player = SystemMusicPlayer.shared
        do {
            // Anything loaded, playing or paused, is a queue somebody built:
            // add to the end of it rather than replacing it.
            if player.queue.currentEntry != nil {
                try await player.queue.insert(song, position: .tail)
                return .queued
            }
            // Nothing loaded: a queue of one is simply playing the song.
            player.queue = [song]
            try await player.play()
            return .playing
        } catch {
            throw MusicCatalogError.unavailable(
                "Apple Music couldn't queue that song. Check your subscription and try again.")
        }
    }
}

#if DEBUG
/// The demo world's queue: always available, never touches the Music app.
struct DemoMusicQueue: MusicQueueing {
    func queueAccess() async -> MusicLibraryAccess { .available }
    func enqueue(catalogID: String) async throws -> MusicQueuePlacement { .queued }
}
#endif
