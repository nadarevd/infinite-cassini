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
    /// Whether `track` is still the last song's, kept up while the Music app's
    /// new item has no name yet (see `resolve`). Nothing may be planted from
    /// it meanwhile: it is the wrong song.
    var isTrackStale: Bool {
        guard let track, let storeID = current?.storeID else { return false }
        return track.providerTrackID != storeID
    }
    /// Position in the current song. Read on demand by `refreshElapsed()`,
    /// because the system player posts no notification as time passes.
    private(set) var elapsed: TimeInterval = 0
    /// Whether the current song's catalogue copy, and so its cover, may
    /// still arrive. The player keeps the last cover on screen meanwhile
    /// rather than flashing a placeholder between two songs.
    private(set) var isResolvingArtwork = false
    /// Which way the newest song change went: forward after next, backward
    /// after back, nil when it came from anywhere else (the Music app,
    /// Control Center, the end of a song). The cover slides in from that side.
    private(set) var songDirection: SkipDirection?
    /// A skip asked for here and not yet seen as a song change.
    @ObservationIgnored private var pendingSkip = PendingSkip()
    /// The current item's own cover, read from the system player and held
    /// in memory with the song it was read for (`ItemArtworkSlot`).
    ///
    /// The catalogue lookup (`resolve`) is the only other source, and it
    /// misses songs the store search cannot match (remasters, region-only
    /// releases, library uploads). Display only: a planted seed takes the
    /// catalogue's URL. Never written to a file: 1.2.4's first try shared
    /// one file per persistent id, which streamed songs do not keep apart,
    /// and URL-keyed caches then showed one song's cover for the next ones.
    private var itemArtwork = ItemArtworkSlot<UIImage>()

    /// True while the item's own cover may still come (it is read, and
    /// re-read briefly, for a streamed item that has not loaded it yet).
    var isReadingItemArtwork: Bool { itemArtwork.isReading }

    /// A handle for the item's own cover, only when it was read for the song
    /// `key` names (a track's `providerTrackID`). The handle names the song
    /// and the read, so no cache keyed on it can serve it for another song.
    func itemArtworkURL(for key: String?) -> URL? { itemArtwork.handle(for: key) }
    /// A seek asked for here, so polls taken before it lands are ignored.
    @ObservationIgnored private var seekHold = SeekHold()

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
        isResolvingArtwork = false
        songDirection = nil
        pendingSkip = PendingSkip()
        seekHold = SeekHold()
        moveItemArtwork(to: nil)
    }

    func play() { reader.perform { $0.play() } }
    func pause() { reader.perform { $0.pause() } }

    func toggle() {
        if current?.isPlaying == true { pause() } else { play() }
    }

    /// The next song in the Music app's queue.
    func skipToNext() {
        pendingSkip.record(.forward)
        reader.perform { $0.skipToNextItem() }
    }

    /// Back, the way every music app does it: to the start of this song once
    /// it has played a few seconds, else to the previous one. Decided on the
    /// reader's queue with a fresh position, since `elapsed` is only polled
    /// while the card shows it.
    func skipBack() {
        pendingSkip.record(.backward)
        reader.read({ player -> SkipBack in
            let action = SkipBack(elapsed: player.currentPlaybackTime)
            switch action {
            case .restart: player.skipToBeginning()
            case .previous: player.skipToPreviousItem()
            }
            return action
        }) { [weak self] action in
            guard let self, action == .restart else { return }
            // Same song, so no slide: the next change is not this one.
            self.pendingSkip.cancel(.backward)
            self.seekHold.hold(at: 0)
            self.elapsed = 0
        }
    }

    /// Moves the Music app to `position` in the current song. Shown at once,
    /// so the scrubber does not jump back while the player catches up.
    func seek(to position: TimeInterval) {
        // A live stream reports no length, and seeking it restarts it.
        guard let current, current.duration > 0, position.isFinite else { return }
        let target = min(max(0, position), current.duration)
        seekHold.hold(at: target)
        elapsed = target
        reader.perform { $0.currentPlaybackTime = target }
    }

    /// Reads the position off the main thread and publishes it here.
    func refreshElapsed() {
        guard current != nil, !isReadingElapsed else { return }
        isReadingElapsed = true
        reader.read({ $0.currentPlaybackTime }) { [weak self] time in
            guard let self else { return }
            self.isReadingElapsed = false
            guard self.current != nil else { return }
            if let position = SystemPlayerSnapshot.position(time), self.seekHold.accepts(position) {
                self.elapsed = position
            }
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
            isResolvingArtwork = false
            moveItemArtwork(to: nil)
            if hadTrack { onCleared?() }
            return
        }
        // Keyed on the song, not the persistent id alone: a streamed item's
        // id is not reliably its own.
        moveItemArtwork(to: ItemArtworkSlot<UIImage>.key(storeID: item.storeID, persistentID: item.persistentID,
                                                         title: item.title ?? "", artist: item.artist ?? ""))

        let next = SystemTrack(storeID: item.storeID,
                               title: item.title ?? "",
                               artist: item.artist ?? "",
                               isPlaying: snapshot.isPlaying,
                               duration: item.duration)
        let previous = current
        current = next
        // A new song starts its own clock; a held seek was the old song's.
        if next.isNewSong(after: previous) { seekHold = SeekHold() }
        if let position = SystemPlayerSnapshot.position(snapshot.elapsed), seekHold.accepts(position) {
            elapsed = position
        }
        // Again once a late title arrives for a song nothing named yet: no
        // track, or still the last song's, kept up while this one was nameless.
        let named = !next.title.isEmpty && !next.artist.isEmpty
        let awaitsName = track == nil
            || (next.storeID != nil && track?.providerTrackID != next.storeID)
        if next.isNewSong(after: previous) { songDirection = pendingSkip.consume() }
        if next.isNewSong(after: previous) || (awaitsName && named) {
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
            // A library-only song has no catalogue entry, so no cover coming.
            isResolvingArtwork = false
            guard !song.title.isEmpty else { track = nil; return }
            track = MusicTrack(provider: .appleMusic,
                               providerTrackID: ItemArtworkSlot<UIImage>.key(storeID: nil, persistentID: persistentID,
                                                                            title: song.title, artist: song.artist)
                                   ?? "library-\(persistentID)",
                               title: song.title, artistName: song.artist,
                               durationMillis: Int(song.duration * 1000))
            return
        }
        // Never "Unknown song". A song with no name yet keeps the last one's
        // track up, as the cover does, so the card and pill never go empty
        // or fall back to a preview between two songs; the name, from the
        // item or the catalogue, replaces it moments later. Only the very
        // first song shows nothing meanwhile.
        if song.title.isEmpty || song.artist.isEmpty {
            // Keep `track` as it is.
        } else {
            track = Self.standIn(storeID: storeID, title: song.title, artist: song.artist, duration: song.duration)
        }
        isResolvingArtwork = true
        lookupTask = Task { [weak self, resolver] in
            var found = await resolver.resolve(storeID: storeID, title: song.title, artist: song.artist)
            // A newer song has its own lookup, and its own say on this flag.
            guard let self, !Task.isCancelled, self.current?.storeID == storeID else { return }
            if let found { self.track = found }
            self.isResolvingArtwork = false
            // Nothing is remembered about a miss, so one more try a little
            // later, with the name the item may have loaded meanwhile: a
            // flaky network or a slow storefront often answers the second
            // time. The cover meanwhile comes from the item itself.
            guard found?.artworkURL == nil else { return }
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled, let now = self.current, now.storeID == storeID else { return }
            found = await resolver.resolve(storeID: storeID, title: now.title, artist: now.artist)
            guard !Task.isCancelled, self.current?.storeID == storeID, let found else { return }
            self.track = found
        }
    }

    // MARK: - The item's own cover

    /// The player is on the song `key` names: a new song drops the last
    /// one's cover and starts reading its own. Any read still running for an
    /// earlier song is void from here (`ItemArtworkSlot.accepts`).
    private func moveItemArtwork(to key: String?) {
        guard let ticket = itemArtwork.moveTo(key) else {
            if key == nil { publishItemArtwork() }
            return
        }
        publishItemArtwork()
        readItemArtwork(ticket)
    }

    /// Reads the item's cover off the main thread, only while the item is
    /// still the song the ticket was taken for, and lands it only if the
    /// ticket is still the newest. A streamed item often has no artwork for
    /// its first second, so an empty read is tried again twice.
    private func readItemArtwork(_ ticket: ItemArtworkSlot<UIImage>.Ticket, attempt: Int = 0) {
        reader.read({ player -> UIImage? in
            guard let item = player.nowPlayingItem else { return nil }
            let storeID = item.playbackStoreID.isEmpty ? nil : item.playbackStoreID
            // Checked again here: the queue may run this after a skip.
            guard ItemArtworkSlot<UIImage>.key(storeID: storeID, persistentID: item.persistentID,
                                               title: item.title ?? "", artist: item.artist ?? "") == ticket.key
            else { return nil }
            return item.artwork?.image(at: CGSize(width: 600, height: 600))
        }) { [weak self] image in
            guard let self else { return }
            let retry = image == nil ? ItemArtworkResult.retryDelay(afterAttempt: attempt) : nil
            guard self.itemArtwork.land(ticket, image, final: retry == nil) else { return }
            self.publishItemArtwork()
            guard let retry else { return }
            Task { [weak self] in
                try? await Task.sleep(for: retry)
                guard let self, self.itemArtwork.accepts(ticket) else { return }
                self.readItemArtwork(ticket, attempt: attempt + 1)
            }
        }
    }

    /// Hands the held cover to the palette, which runs off the main actor.
    private func publishItemArtwork() {
        ItemArtworkImages.shared.set(itemArtwork.key, generation: itemArtwork.generation, image: itemArtwork.picture)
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

/// Which way a skip moved through the Music app's queue.
enum SkipDirection: Sendable, Equatable {
    case forward, backward
}

/// What back does: restart the song, or go to the previous one.
///
/// Every music app's rule. Pressing back three seconds into a song almost
/// always means "again"; pressing it right at the start means "the one
/// before". Pure, so `PlayerTransportTests` pins the threshold.
enum SkipBack: Sendable, Equatable {
    case restart, previous

    static let restartAfter: TimeInterval = 3

    init(elapsed: TimeInterval) {
        self = elapsed.isFinite && elapsed > Self.restartAfter ? .restart : .previous
    }
}

/// The rules for the item's own cover. Pure, for `NowPlayingArtworkTests`.
enum ItemArtworkResult {
    /// An empty read is tried again after 1 s and 3 s, then left: a song
    /// with no artwork at all keeps the catalogue's, or the placeholder.
    static func retryDelay(afterAttempt attempt: Int) -> Duration? {
        let delays: [Duration] = [.seconds(1), .seconds(3)]
        return attempt < delays.count ? delays[attempt] : nil
    }
}

/// The Music app song's own cover, held with the song it was read for.
///
/// The one rule: a picture is only ever handed out for the song it was read
/// for. Every song change starts a new generation, so a read that finishes
/// after a skip (reads can come back in any order) is void. Generic over the
/// picture so `NowPlayingArtworkTests` can race reads without images.
struct ItemArtworkSlot<Picture> {
    /// One read: the song it is for, and the generation it was started in.
    struct Ticket: Equatable, Sendable {
        let generation: Int
        let key: String
    }

    /// The song the player is on, nil when nothing is playing.
    private(set) var key: String?
    private(set) var generation = 0
    /// The cover read for `key`, nil until a read lands.
    private(set) var picture: Picture?
    private(set) var isReading = false

    /// A song's key: its store id, which a track's `providerTrackID` also
    /// is; else, for a library-only song, its persistent id, or its name
    /// when the id is 0. Nil for an item with nothing to tell it apart yet.
    static func key(storeID: String?, persistentID: UInt64, title: String, artist: String) -> String? {
        if let storeID, !storeID.isEmpty { return storeID }
        if persistentID != 0 { return "library-\(persistentID)" }
        guard !title.isEmpty else { return nil }
        return "library-\(title)|\(artist)"
    }

    /// The player is now on `key`. A ticket for a fresh read when the song
    /// changed; nil when it did not (its read is done or running), or when
    /// there is nothing to read.
    mutating func moveTo(_ key: String?) -> Ticket? {
        guard key != self.key else { return nil }
        generation += 1
        self.key = key
        picture = nil
        isReading = key != nil
        return key.map { Ticket(generation: generation, key: $0) }
    }

    /// Whether `ticket` is still the newest read, for the song still playing.
    func accepts(_ ticket: Ticket) -> Bool {
        ticket.generation == generation && ticket.key == key
    }

    /// A read came back. False, and nothing changes, when it is void. An
    /// empty read keeps `isReading` unless it was the last try.
    mutating func land(_ ticket: Ticket, _ picture: Picture?, final: Bool) -> Bool {
        guard accepts(ticket) else { return false }
        if let picture {
            self.picture = picture
            isReading = false
        } else if final {
            isReading = false
        }
        return true
    }

    /// The cover for the song `key` names, nil for any other song.
    func picture(for key: String?) -> Picture? {
        guard let key, key == self.key else { return nil }
        return picture
    }

    /// The handle the views load the cover through, for that song only.
    func handle(for key: String?) -> URL? {
        guard let key, picture(for: key) != nil else { return nil }
        return ItemArtworkImages.url(key: key, generation: generation)
    }
}

/// The held cover, for code off the main actor (the palette) and for
/// `SongArtwork`, looked up by handle.
///
/// A handle is `meadow-item-artwork://cover?k=<song>&g=<generation>`: it
/// names one read of one song, and resolves only while that read is the one
/// held. A handle for any other song or read gets nothing, never a picture.
final class ItemArtworkImages: @unchecked Sendable {
    static let shared = ItemArtworkImages()
    static let scheme = "meadow-item-artwork"

    private let lock = NSLock()
    private var key: String?
    private var generation = 0
    private var image: UIImage?

    func set(_ key: String?, generation: Int, image: UIImage?) {
        lock.withLock {
            self.key = key
            self.generation = generation
            self.image = image
        }
    }

    /// The image `url` names, only while it is still the one held.
    func image(for url: URL) -> UIImage? {
        guard let (key, generation) = Self.parse(url) else { return nil }
        return lock.withLock {
            key == self.key && generation == self.generation ? image : nil
        }
    }

    static func url(key: String, generation: Int) -> URL? {
        var parts = URLComponents()
        parts.scheme = scheme
        parts.host = "cover"
        parts.queryItems = [URLQueryItem(name: "k", value: key), URLQueryItem(name: "g", value: String(generation))]
        return parts.url
    }

    static func isHandle(_ url: URL?) -> Bool { url?.scheme == scheme }

    static func parse(_ url: URL) -> (key: String, generation: Int)? {
        guard isHandle(url),
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let key = items.first(where: { $0.name == "k" })?.value,
              let generation = items.first(where: { $0.name == "g" })?.value.flatMap(Int.init)
        else { return nil }
        return (key, generation)
    }
}

/// A seek waiting to show up in the system player's position.
///
/// The seek is a queued call to the media server, and a poll taken just
/// before or after it can still report the old position, which made the
/// scrubber jump back for a moment. Polls are ignored until one lands near
/// the target, or `patience` passes (the seek went somewhere else, or failed).
struct SeekHold: Equatable {
    static let tolerance: TimeInterval = 1.5
    static let patience: TimeInterval = 1

    private(set) var target: TimeInterval?
    private(set) var at: Date?

    mutating func hold(at target: TimeInterval, now: Date = .now) {
        self.target = target
        at = now
    }

    /// Whether a polled `position` may be shown. One near the target, or
    /// any after the wait, ends the hold.
    mutating func accepts(_ position: TimeInterval, now: Date = .now) -> Bool {
        guard let target, let at else { return true }
        if abs(position - target) <= Self.tolerance || now.timeIntervalSince(at) > Self.patience {
            self = SeekHold()
            return true
        }
        return false
    }
}

/// A skip asked for in Meadow, waiting for the song change it causes.
///
/// The change arrives later, as a notification, and may never arrive (the
/// queue had nothing next). A skip older than `lifetime` is forgotten, so a
/// song change much later from the Music app is not mistaken for it.
struct PendingSkip: Equatable {
    static let lifetime: TimeInterval = 4

    private(set) var direction: SkipDirection?
    private(set) var at: Date?

    mutating func record(_ direction: SkipDirection, now: Date = .now) {
        self.direction = direction
        at = now
    }

    mutating func clear() {
        direction = nil
        at = nil
    }

    /// Forgets a skip that turned out not to change the song (back that
    /// restarted), unless a newer skip has replaced it since.
    mutating func cancel(_ direction: SkipDirection) {
        if self.direction == direction { clear() }
    }

    /// The direction of the song change happening now, used up by it.
    mutating func consume(now: Date = .now) -> SkipDirection? {
        defer { clear() }
        guard let direction, let at, now.timeIntervalSince(at) <= Self.lifetime else { return nil }
        return direction
    }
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
