import Foundation
import AVFoundation
import Observation

/// Plays 30-second song previews (AVPlayer over the preview URL). Works with
/// every provider — previews don't require a music subscription.
@MainActor
@Observable
final class PreviewPlayer {

    private(set) var nowPlaying: MusicTrack?
    private(set) var isPlaying = false

    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?

    func play(_ track: MusicTrack) {
        guard let url = track.previewURL else { return }

        if nowPlaying?.id == track.id, let player {
            player.play()
            isPlaying = true
            return
        }

        stop()
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)

        let item = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: item)
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.isPlaying = false
                }
            }

        player = newPlayer
        nowPlaying = track
        newPlayer.play()
        isPlaying = true
    }

    func pause() {
        player?.pause()
        isPlaying = false
    }

    func toggle(_ track: MusicTrack) {
        if nowPlaying?.id == track.id, isPlaying {
            pause()
        } else {
            play(track)
        }
    }

    func stop() {
        player?.pause()
        player = nil
        nowPlaying = nil
        isPlaying = false
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    func isCurrent(_ track: MusicTrack) -> Bool { nowPlaying?.id == track.id }
}
