import Foundation
import AVFoundation
import Observation

/// Plays 30-second song previews (AVPlayer over the preview URL). Works with
/// every provider — previews don't require a music subscription.
///
/// Loading is surfaced rather than hidden: a preview URL always costs a network
/// round trip, so callers can show a spinner between the tap and the first note.
@MainActor
@Observable
final class PreviewPlayer {

    private(set) var nowPlaying: MusicTrack?
    private(set) var isPlaying = false
    /// The track currently being fetched, if any.
    private(set) var loadingTrackID: MusicTrack.ID?
    /// The seed the current track was played from, so the now-playing bar can
    /// open it. Nil when a track is auditioned from search.
    private(set) var nowPlayingSeed: Seed?
    /// The profile song the current track was played from, so the now-playing
    /// bar can open it the way it opens a seed. Nil otherwise.
    private(set) var nowPlayingRepeat: RepeatSong?
    /// How far into the current preview playback is, in seconds. Ticks four
    /// times a second while playing, which is smooth enough for a progress bar
    /// and a "0:13" label without re-rendering the panel every frame.
    private(set) var elapsed: TimeInterval = 0
    /// Length of the current preview (about 30 s), once the item knows it.
    /// Nil while loading, so a progress bar can wait rather than guess.
    private(set) var duration: TimeInterval?

    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    /// Token from `addPeriodicTimeObserver`. It belongs to one `AVPlayer` and
    /// has to be handed back to that same player, so it is removed before the
    /// player is dropped, never after.
    private var timeObserver: Any?
    /// The 30s preview ran to the end — the item is parked at its duration, so
    /// the next play has to rewind before it will make a sound.
    private var didFinish = false
    private var loadTask: Task<Void, Never>?

    /// Runs before every play, so another player can give way. Set by
    /// `AppModel` while the Music app is being shown, which pauses it: iOS
    /// would interrupt it anyway, but the pill has to know it lost.
    var onWillPlay: (() -> Void)?

    func play(_ track: MusicTrack, from seed: Seed? = nil, repeatSong: RepeatSong? = nil) {
        guard let url = track.previewURL else { return }
        onWillPlay?()
        // Whichever started it last is what the bar opens.
        if seed != nil { nowPlayingSeed = seed; nowPlayingRepeat = nil }
        if repeatSong != nil { nowPlayingRepeat = repeatSong; nowPlayingSeed = nil }

        // Same track already loaded — just resume.
        if nowPlaying?.id == track.id, let player {
            if didFinish {
                player.seek(to: .zero)
                didFinish = false
                elapsed = 0
            }
            player.play()
            isPlaying = true
            return
        }

        stop()
        nowPlaying = track
        nowPlayingSeed = seed
        nowPlayingRepeat = repeatSong
        loadingTrackID = track.id

        loadTask = Task { [weak self] in
            let asset = AVURLAsset(url: url)
            let playable = (try? await asset.load(.isPlayable)) ?? false

            guard let self, !Task.isCancelled else { return }
            // A newer tap superseded this one while the asset was loading.
            guard self.nowPlaying?.id == track.id else { return }

            guard playable else {
                self.loadingTrackID = nil
                self.nowPlaying = nil
                self.nowPlayingSeed = nil
                self.nowPlayingRepeat = nil
                return
            }

            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try? AVAudioSession.sharedInstance().setActive(true)

            let item = AVPlayerItem(asset: asset)
            self.endObserver = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification,
                object: item, queue: .main) { [weak self] _ in
                    Task { @MainActor in
                        self?.isPlaying = false
                        self?.didFinish = true
                        // The last periodic tick can land a fraction short of
                        // the end; a finished bar should read full.
                        if let duration = self?.duration { self?.elapsed = duration }
                    }
                }

            let newPlayer = AVPlayer(playerItem: item)
            self.player = newPlayer
            self.timeObserver = newPlayer.addPeriodicTimeObserver(
                forInterval: CMTime(value: 1, timescale: 4),
                queue: .main) { [weak self] time in
                    // Delivered on the main queue, so this is already the main
                    // actor; hopping through a Task would only add latency.
                    MainActor.assumeIsolated {
                        self?.tick(time, item: item)
                    }
                }
            self.didFinish = false
            self.loadingTrackID = nil
            newPlayer.play()
            self.isPlaying = true
        }
    }

    func pause() {
        player?.pause()
        isPlaying = false
    }

    func toggle(_ track: MusicTrack, from seed: Seed? = nil, repeatSong: RepeatSong? = nil) {
        if nowPlaying?.id == track.id, isPlaying {
            pause()
        } else {
            play(track, from: seed, repeatSong: repeatSong)
        }
    }

    func stop() {
        loadTask?.cancel()
        loadTask = nil
        player?.pause()
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        player = nil
        elapsed = 0
        duration = nil
        nowPlaying = nil
        nowPlayingSeed = nil
        nowPlayingRepeat = nil
        isPlaying = false
        didFinish = false
        loadingTrackID = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    private func tick(_ time: CMTime, item: AVPlayerItem) {
        // A stale tick from a player that has since been replaced must not
        // write its position over the new track's.
        guard player?.currentItem === item else { return }
        if time.isNumeric { elapsed = max(0, time.seconds) }
        // The item's duration is indefinite until it has loaded enough to
        // know, so it is picked up from the first tick that has it.
        if duration == nil, item.duration.isNumeric, item.duration.seconds > 0 {
            duration = item.duration.seconds
        }
    }

    func isCurrent(_ track: MusicTrack) -> Bool { nowPlaying?.id == track.id }

    func isLoading(_ track: MusicTrack) -> Bool { loadingTrackID == track.id }
}
