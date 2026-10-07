import SwiftUI

/// The progress bar for `track`, reading the playback position itself.
///
/// The position ticks four times a second (twice for the Music app). Read by
/// the panel and handed down, every tick re-evaluated the whole player,
/// including the thread it keeps mounted behind the card; read here, only
/// this bar redraws.
struct LivePlaybackProgressBar: View {
    var track: MusicTrack

    @Environment(AppModel.self) private var model

    /// The Music app's song reads the system player, and runs the whole song
    /// rather than thirty seconds.
    private var isAppleMusic: Bool { model.appleMusicTrack?.id == track.id }

    /// How far into `track` playback is: zero unless it is the one loaded.
    private var elapsed: TimeInterval {
        if isAppleMusic { return model.systemMusic.elapsed }
        return model.player.isCurrent(track) ? model.player.elapsed : 0
    }

    private var duration: TimeInterval {
        if isAppleMusic, let current = model.systemMusic.current { return current.duration }
        return (model.player.isCurrent(track) ? model.player.duration : nil)
            ?? PlaybackProgressBar.previewLength
    }

    var body: some View {
        PlaybackProgressBar(elapsed: elapsed, duration: duration)
    }
}
