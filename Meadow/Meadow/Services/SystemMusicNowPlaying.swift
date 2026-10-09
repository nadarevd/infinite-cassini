import Foundation
import MediaPlayer
import Observation
import UIKit

/// What the Music app is playing, so the pill can show it and act as a remote.
///
/// Built on the system music player rather than MusicKit's catalogue API: it
/// needs only Media Library permission, not a paid MusicKit service, and it is
/// the one player that sees songs started outside Meadow.
///
/// Opt-in, and inert until `start()`. With the setting off nothing is
/// registered, so a person who never asked is never asked for permission and
/// never has their listening read.
@MainActor
@Observable
final class SystemMusicNowPlaying {

    /// The system player's current item, reduced to what the pill needs.
    struct SystemTrack: Equatable {
        /// The Apple Music store id. Nil for a song that is only in the
        /// library, such as an imported file, which has no catalogue entry to
        /// plant.
        var storeID: String?
        var title: String
        var artist: String
        var isPlaying: Bool
        var duration: TimeInterval

        func isNewSong(after previous: SystemTrack?) -> Bool {
            storeID != previous?.storeID || title != previous?.title
        }

        /// How the Music app started, if it did: paused to playing, or a new
        /// song while playing. Which of the two brings the pill back is the
        /// person's choice (`AppleMusicInPlayer`).
        func start(after previous: SystemTrack?) -> AppleMusicInPlayer.Start? {
            guard isPlaying else { return nil }
            if previous?.isPlaying != true { return .fromStopped }
            return isNewSong(after: previous) ? .newSong : nil
        }
    }

    private(set) var current: SystemTrack?
    /// The current item as a Meadow track. Filled from the item at once, then
    /// replaced by the catalogue's copy, which has the cover and the preview.
    private(set) var track: MusicTrack?
    /// Position in the current song. Read on demand by `refreshElapsed()`,
    /// because the system player posts no notification as time passes.
    private(set) var elapsed: TimeInterval = 0

    /// Called when the Music app starts playing or moves to a new song while
    /// playing, which is what "whatever started last wins" keys on.
    var onStartedPlaying: ((AppleMusicInPlayer.Start) -> Void)?
    /// Called when the Music app has nothing loaded any more.
    var onCleared: (() -> Void)?
    /// Called after every re-read, whatever changed. Auto-plant looks then.
    var onChanged: (() -> Void)?

    private let system = MPMusicPlayerController.systemMusicPlayer
    private let catalog = ITunesCatalog()
    private var observers: [NSObjectProtocol] = []
    private var lookupTask: Task<Void, Never>?

    var isRunning: Bool { !observers.isEmpty }

    /// Whether Meadow may read the Music app, asking first if nobody has said.
    static func requestAuthorization() async -> Bool {
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized: return true
        case .notDetermined:
            let status = await withCheckedContinuation { continuation in
                MPMediaLibrary.requestAuthorization { continuation.resume(returning: $0) }
            }
            return status == .authorized
        default: return false
        }
    }

    static var isAuthorized: Bool { MPMediaLibrary.authorizationStatus() == .authorized }

    func start() {
        guard !isRunning else { return }
        system.beginGeneratingPlaybackNotifications()
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            .MPMusicPlayerControllerNowPlayingItemDidChange,
            .MPMusicPlayerControllerPlaybackStateDidChange,
            // iOS does not deliver the two above while Meadow is in the
            // background, so whatever changed meanwhile is read on return.
            UIApplication.didBecomeActiveNotification,
        ]
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
        refresh()
    }

    func stop() {
        guard isRunning else { return }
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        system.endGeneratingPlaybackNotifications()
        lookupTask?.cancel()
        lookupTask = nil
        current = nil
        track = nil
        elapsed = 0
    }

    func play() { system.play() }
    func pause() { system.pause() }

    func toggle() {
        if current?.isPlaying == true { pause() } else { play() }
    }

    func refreshElapsed() {
        guard current != nil else { return }
        let time = system.currentPlaybackTime
        if time.isFinite { elapsed = max(0, time) }
    }

    /// Re-reads the item and the playback state.
    private func refresh() {
        guard let item = system.nowPlayingItem else {
            let hadTrack = current != nil
            lookupTask?.cancel()
            current = nil
            track = nil
            elapsed = 0
            if hadTrack { onCleared?() }
            return
        }

        let storeID = Self.storeID(of: item)
        let next = SystemTrack(storeID: storeID,
                               title: item.title ?? "Unknown song",
                               artist: item.artist ?? "Unknown artist",
                               isPlaying: system.playbackState == .playing,
                               duration: item.playbackDuration)
        let previous = current
        current = next
        refreshElapsed()
        if next.isNewSong(after: previous) { resolve(next, persistentID: item.persistentID) }
        if let start = next.start(after: previous) { onStartedPlaying?(start) }
        onChanged?()
    }

    /// An empty string is what the system player reports for a library-only
    /// song, not a missing value.
    private static func storeID(of item: MPMediaItem) -> String? {
        item.playbackStoreID.isEmpty ? nil : item.playbackStoreID
    }

    /// What is playing right now, read straight from the system player rather
    /// than from `current`. In the background iOS posts none of the
    /// notifications `current` follows, but the player still answers.
    func listening() -> AutoPlantRule.Listening? {
        guard isRunning, let item = system.nowPlayingItem else { return nil }
        let time = system.currentPlaybackTime
        return AutoPlantRule.Listening(storeID: Self.storeID(of: item),
                                       title: item.title ?? "Unknown song",
                                       artist: item.artist ?? "Unknown artist",
                                       isPlaying: system.playbackState == .playing,
                                       elapsed: time.isFinite ? max(0, time) : 0,
                                       duration: item.playbackDuration)
    }

    /// The Meadow track to plant for `storeID`: the copy already resolved for
    /// the pill if it is this song, else a catalogue lookup, else the same
    /// stand-in the pill plants before its lookup returns.
    func plantableTrack(storeID: String, for song: AutoPlantRule.Listening) async -> MusicTrack {
        if let track, track.providerTrackID == storeID { return track }
        if let found = try? await catalog.lookup(id: storeID) { return found }
        return Self.standIn(storeID: storeID, title: song.title, artist: song.artist, duration: song.duration)
    }

    private static func standIn(storeID: String, title: String, artist: String,
                                duration: TimeInterval) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: storeID,
                   title: title, artistName: artist,
                   durationMillis: Int(duration * 1000),
                   externalURL: MusicTrack.storeURL(provider: nil, trackID: storeID))
    }

    /// Gives the pill something to show straight away, then swaps in the
    /// catalogue's copy once the lookup returns.
    ///
    /// The stand-in for a store song already carries the store id as a preview
    /// catalogue id, so the planted-seed match works before the network does.
    /// A library-only song keeps its stand-in: it has no id to look up, and it
    /// is told apart from plantable songs by its provider.
    private func resolve(_ song: SystemTrack, persistentID: MPMediaEntityPersistentID) {
        lookupTask?.cancel()
        guard let storeID = song.storeID else {
            track = MusicTrack(provider: .appleMusic, providerTrackID: "library-\(persistentID)",
                               title: song.title, artistName: song.artist,
                               durationMillis: Int(song.duration * 1000))
            return
        }
        track = Self.standIn(storeID: storeID, title: song.title, artist: song.artist, duration: song.duration)
        lookupTask = Task { [weak self, catalog] in
            guard let found = try? await catalog.lookup(id: storeID) else { return }
            guard let self, !Task.isCancelled, self.current?.storeID == storeID else { return }
            self.track = found
        }
    }

    #if DEBUG
    /// Stands in for the Music app in previews, where there is no system player.
    func mock(_ track: MusicTrack, isPlaying: Bool = true, elapsed: TimeInterval = 42) {
        current = SystemTrack(storeID: track.provider == .previewCatalog ? track.providerTrackID : nil,
                              title: track.title, artist: track.artistName,
                              isPlaying: isPlaying, duration: 214)
        self.track = track
        self.elapsed = elapsed
    }
    #endif
}
