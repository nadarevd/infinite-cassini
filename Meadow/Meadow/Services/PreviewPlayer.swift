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

    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?
    /// The 30s preview ran to the end — the item is parked at its duration, so
    /// the next play has to rewind before it will make a sound.
    private var didFinish = false
    private var loadTask: Task<Void, Never>?

    func play(_ track: MusicTrack, from seed: Seed? = nil) {
        guard let url = track.previewURL else { return }
        if seed != nil { nowPlayingSeed = seed }

        // Same track already loaded — just resume.
        if nowPlaying?.id == track.id, let player {
            if didFinish {
                player.seek(to: .zero)
                didFinish = false
            }
            player.play()
            isPlaying = true
            return
        }

        stop()
        nowPlaying = track
        nowPlayingSeed = seed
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
                    }
                }

            let newPlayer = AVPlayer(playerItem: item)
            self.player = newPlayer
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

    func toggle(_ track: MusicTrack, from seed: Seed? = nil) {
        if nowPlaying?.id == track.id, isPlaying {
            pause()
        } else {
            play(track, from: seed)
        }
    }

    func stop() {
        loadTask?.cancel()
        loadTask = nil
        player?.pause()
        player = nil
        nowPlaying = nil
        nowPlayingSeed = nil
        isPlaying = false
        didFinish = false
        loadingTrackID = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    func isCurrent(_ track: MusicTrack) -> Bool { nowPlaying?.id == track.id }

    func isLoading(_ track: MusicTrack) -> Bool { loadingTrackID == track.id }
}
