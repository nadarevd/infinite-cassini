import SwiftUI

/// The row under a repeat song's track: the seed row with everything about
/// a place taken out.
///
/// No heart, no Collect, no pickups, no distance and no Info (whose facts are
/// time left and where it grows). What stays is what any song has: the full
/// song in Apple Music, the My Meadow playlist, and how much has been said.
struct PlayerRepeatChipRow: View {
    var song: RepeatSong
    /// Nil until the thread has loaded, or when the server has none yet.
    var commentCount: Int?

    @Environment(AppModel.self) private var model

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = PlayerChipRowLayout.make(typeSize)
        layout {
            HStack(spacing: 3) {
                if let url = song.track.externalURL {
                    Link(destination: url) {
                        PlayerChip(icon: Image(systemName: "apple.logo"), iconInset: 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Play on Apple Music")
                }
                if model.offersMyMeadow {
                    MyMeadowChip(track: song.track)
                }
                if model.offersAppleMusicQueue(for: song.track) {
                    AppleMusicQueueChip(track: song.track)
                }
            }
            .fixedSize()
            .layoutPriority(1)

            // Stacked, a spacer would stretch the row to fill the panel.

            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }

            HStack(spacing: 0) {
                PlayerStat(icon: Image(systemName: "repeat"), text: "On repeat",
                           accessibilityText: "On \(song.owner.displayName)'s profile", iconInset: 2)
                if let commentCount {
                    PlayerStat(icon: Image(.commentText), text: commentCount.compactCount,
                               accessibilityText: commentCount == 1 ? "1 comment" : "\(commentCount) comments")
                }
            }
            .lineLimit(1)
            .fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
