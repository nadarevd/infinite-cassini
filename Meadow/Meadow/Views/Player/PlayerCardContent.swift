import SwiftUI

/// The opened seed at a glance: the track, how far through it is, and the row of
/// counts that decide whether it is worth walking to.
struct PlayerCardContent: View {
    var seed: Seed
    var elapsed: TimeInterval
    var duration: TimeInterval
    var toggleLike: () -> Void
    var collect: () async -> Void

    var body: some View {
        VStack(spacing: 9) {
            // Figma insets the track row a further 10pt on the right only,
            // which keeps the play button off the panel's rounded corner.
            PlayerTrackRow(track: seed.track, seed: seed)
                .padding(.trailing, 10)

            PlaybackProgressBar(elapsed: elapsed, duration: duration)
                .padding(.horizontal, 4)
                .padding(.top, 7)

            PlayerChipRow(seed: seed, toggleLike: toggleLike, collect: collect,
                          appleMusicURL: seed.track.externalURL)
        }
        .padding(.horizontal, 20)
    }
}
