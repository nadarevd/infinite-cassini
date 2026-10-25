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
        /// Empty, not "Unknown", while a streamed item has not loaded its
        /// metadata yet. The catalogue fills it in (`track`).
        var title: String
        var artist: String
        var isPlaying: Bool
        var duration: TimeInterval

        func isNewSong(after previous: SystemTrack?) -> Bool {
            // A store song is its id: its title arriving late is not a new song.
            if let storeID, let previousID = previous?.storeID { return storeID != previousID }
            return storeID != previous?.storeID || title != previous?.title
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

    /// Created on first use, not with the model: touching the system player
    /// at launch costs time before the first frame, for a feature that is
    /// off for most people.
    @ObservationIgnored private lazy var system = MPMusicPlayerController.systemMusicPlayer
    /// Every read of the system player goes through here, off the main
    /// thread: each one is a synchronous XPC call to the media server, which
    /// can stall for seconds (a 0x8BADF00D watchdog kill in 0.3.3 was the
    /// 500 ms elapsed poll blocked on `currentPlaybackTime`).
    @ObservationIgnored private lazy var reader = SystemPlayerReader(player: system)
    /// A poll that finds a read still in flight skips rather than queueing.
    private var isReadingElapsed = false
    private var refreshGeneration = 0
    private let resolver = NowPlayingResolver(
        lookups: [{ try await ITunesCatalog().lookup(id: $0) },
                  { try await AppleMusicCatalog.catalogSong(id: $0) }],
        search: { try await ITunesCatalog().search($0, limit: 10) })
    private var observers: [NSObjectProtocol] = []
    private var lookupTask: Task<Void, Never>?
    private var rereadTask: Task<Void, Never>?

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
        rereadTask?.cancel()
        rereadTask = nil
        current = nil
        track = nil
        elapsed = 0
    }

    func play() { reader.perform { $0.play() } }
    func pause() { reader.perform { $0.pause() } }

    func toggle() {
        if current?.isPlaying == true { pause() } else { play() }
    }

    /// Reads the position off the main thread and publishes it here.
    func refreshElapsed() {
        guard current != nil, !isReadingElapsed else { return }
        isReadingElapsed = true
        reader.read({ $0.currentPlaybackTime }) { [weak self] time in
            guard let self else { return }
            self.isReadingElapsed = false
            guard self.current != nil else { return }
            if let position = SystemPlayerSnapshot.position(time) { self.elapsed = position }
        }
    }

    /// Re-reads the item and the playback state, off the main thread. Only
    /// the newest read is applied, so a slow one never overwrites a later one.
    private func refresh() {
        refreshGeneration += 1
        let generation = refreshGeneration
        reader.read(SystemPlayerSnapshot.init(player:)) { [weak self] snapshot in
            guard let self, self.isRunning, generation == self.refreshGeneration else { return }
            self.apply(snapshot)
        }
    }

    private func apply(_ snapshot: SystemPlayerSnapshot) {
        guard let item = snapshot.item else {
            let hadTrack = current != nil
            lookupTask?.cancel()
            current = nil
            track = nil
            elapsed = 0
            if hadTrack { onCleared?() }
            return
        }

        let next = SystemTrack(storeID: item.storeID,
                               title: item.title ?? "",
                               artist: item.artist ?? "",
                               isPlaying: snapshot.isPlaying,
                               duration: item.duration)
        let previous = current
        current = next
        if let position = SystemPlayerSnapshot.position(snapshot.elapsed) { elapsed = position }
        // Again once a late title arrives for a song nothing named yet.
        if next.isNewSong(after: previous) || (track == nil && !next.title.isEmpty && !next.artist.isEmpty) {
            resolve(next, persistentID: item.persistentID)
        }
        if next.title.isEmpty || next.artist.isEmpty { rereadSoon() }
        if let start = next.start(after: previous) { onStartedPlaying?(start) }
        onChanged?()
    }

    /// A streamed item can arrive before its title and artist, and the
    /// player posts nothing when they load, so look again shortly.
    private func rereadSoon() {
        guard rereadTask == nil else { return }
        rereadTask = Task { [weak self] in
            for delay in [1, 3, 8] {
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !Task.isCancelled else { return }
                guard let current = self.current, current.title.isEmpty || current.artist.isEmpty else { break }
                self.refresh()
            }
            self?.rereadTask = nil
        }
    }

    /// What is playing right now, read straight from the system player rather
    /// than from `current`. In the background iOS posts none of the
    /// notifications `current` follows, but the player still answers.
    func listening() async -> AutoPlantRule.Listening? {
        guard isRunning else { return nil }
        let snapshot = await reader.read(SystemPlayerSnapshot.init(player:))
        guard isRunning, let item = snapshot.item else { return nil }
        let storeID = item.storeID
        // The item's own words first, else the catalogue's. Empty when
        // neither knows yet, which auto-plant refuses.
        let resolved = storeID != nil && track?.providerTrackID == storeID ? track : nil
        return AutoPlantRule.Listening(storeID: storeID,
                                       title: item.title ?? resolved?.title ?? "",
                                       artist: item.artist ?? resolved?.artistName ?? "",
                                       isPlaying: snapshot.isPlaying,
                                       elapsed: SystemPlayerSnapshot.position(snapshot.elapsed) ?? 0,
                                       duration: item.duration)
    }

    /// The Meadow track to plant for `storeID`: the catalogue copy already
    /// resolved for the pill if it has a cover, else a fresh resolution with
    /// its retries, else the stand-in, so a song is still planted offline.
    ///
    /// The pill's `track` starts as that stand-in, without a cover, and was
    /// once planted as is whenever the lookup had not answered yet.
    func plantableTrack(storeID: String, for song: AutoPlantRule.Listening) async -> MusicTrack {
        if let track, track.providerTrackID == storeID, track.artworkURL != nil { return track }
        if let found = await resolver.resolve(storeID: storeID, title: song.title, artist: song.artist) {
            return found
        }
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
            guard !song.title.isEmpty else { track = nil; return }
            track = MusicTrack(provider: .appleMusic, providerTrackID: "library-\(persistentID)",
                               title: song.title, artistName: song.artist,
                               durationMillis: Int(song.duration * 1000))
            return
        }
        // Nothing rather than "Unknown song" until the catalogue names it.
        if song.title.isEmpty || song.artist.isEmpty {
            if track?.providerTrackID != storeID { track = nil }
        } else {
            track = Self.standIn(storeID: storeID, title: song.title, artist: song.artist, duration: song.duration)
        }
        lookupTask = Task { [weak self, resolver] in
            guard let found = await resolver.resolve(storeID: storeID, title: song.title, artist: song.artist)
            else { return }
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

/// One read of the system player, as plain values that may cross threads.
struct SystemPlayerSnapshot: Sendable, Equatable {
    struct Item: Sendable, Equatable {
        /// Nil for a library-only song: the player reports an empty string.
        var storeID: String?
        var title: String?
        var artist: String?
        var duration: TimeInterval
        var persistentID: MPMediaEntityPersistentID
    }

    var item: Item?
    var isPlaying: Bool
    var elapsed: TimeInterval

    init(item: Item?, isPlaying: Bool, elapsed: TimeInterval) {
        self.item = item
        self.isPlaying = isPlaying
        self.elapsed = elapsed
    }

    /// Called on the reader's queue, never the main thread.
    init(player: MPMusicPlayerController) {
        let item = player.nowPlayingItem
        self.item = item.map {
            Item(storeID: $0.playbackStoreID.isEmpty ? nil : $0.playbackStoreID,
                 title: $0.title, artist: $0.artist, duration: $0.playbackDuration,
                 persistentID: $0.persistentID)
        }
        isPlaying = player.playbackState == .playing
        elapsed = item == nil ? 0 : player.currentPlaybackTime
    }

    /// The player's position as the pill shows it; nil when it is not a time.
    static func position(_ time: TimeInterval) -> TimeInterval? {
        time.isFinite ? max(0, time) : nil
    }
}

/// Runs the system player's blocking calls on one serial queue and hands
/// the answers back on the main actor.
final class SystemPlayerReader: @unchecked Sendable {
    private let player: MPMusicPlayerController
    private let queue = DispatchQueue(label: "net.sheepjet.meadow.system-music", qos: .userInitiated)

    init(player: MPMusicPlayerController) { self.player = player }

    func read<T: Sendable>(_ body: @escaping @Sendable (MPMusicPlayerController) -> T,
                           then deliver: @escaping @MainActor @Sendable (T) -> Void) {
        queue.async { [player] in
            let value = body(player)
            Task { @MainActor in deliver(value) }
        }
    }

    func read<T: Sendable>(_ body: @escaping @Sendable (MPMusicPlayerController) -> T) async -> T {
        await withCheckedContinuation { continuation in
            queue.async { [player] in continuation.resume(returning: body(player)) }
        }
    }

    func perform(_ body: @escaping @Sendable (MPMusicPlayerController) -> Void) {
        queue.async { [player] in body(player) }
    }
}
