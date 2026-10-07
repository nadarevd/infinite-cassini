import SwiftUI

/// The opened seed at a glance: the track, how far through it is, and the row of
/// counts that decide whether it is worth walking to.
///
/// Equatable on what it draws, not on its actions: the panel re-evaluates on
/// every frame of a held drag, and the card it is sliding over has not
/// changed. Its closures act on `seed`, which is compared, so a stale one is
/// never kept.
struct PlayerCardContent: View, Equatable {
    var seed: Seed
    /// A fixed position, for a card drawn from fixture data (the tour). Nil
    /// reads the live one.
    var stagedProgress: (elapsed: TimeInterval, duration: TimeInterval)? = nil
    var toggleLike: () -> Void
    var collect: () async -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.seed == rhs.seed
            && lhs.stagedProgress?.elapsed == rhs.stagedProgress?.elapsed
            && lhs.stagedProgress?.duration == rhs.stagedProgress?.duration
    }

    var body: some View {
        VStack(spacing: 9) {
            // Figma insets the track row a further 10pt on the right only,
            // which keeps the play button off the panel's rounded corner.
            PlayerTrackRow(track: seed.track, seed: seed)
                .padding(.trailing, 10)

            Group {
                if let stagedProgress {
                    PlaybackProgressBar(elapsed: stagedProgress.elapsed, duration: stagedProgress.duration)
                } else {
                    LivePlaybackProgressBar(track: seed.track)
                }
            }
                .padding(.horizontal, 4)
                .padding(.top, 7)

            PlayerChipRow(seed: seed, toggleLike: toggleLike, collect: collect,
                          appleMusicURL: seed.track.externalURL)
        }
        .padding(.horizontal, 20)
    }
}
