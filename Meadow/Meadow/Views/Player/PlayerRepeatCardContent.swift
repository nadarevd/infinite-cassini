import SwiftUI

/// A profile's repeat song at a glance, in the card a seed opens in: the
/// track, how far through it is, and its row. See `PlayerCardContent`.
struct PlayerRepeatCardContent: View, Equatable {
    var song: RepeatSong
    var commentCount: Int?

    var body: some View {
        VStack(spacing: 9) {
            PlayerTrackRow(track: song.track, repeatSong: song)
                .padding(.trailing, 10)

            LivePlaybackProgressBar(track: song.track)
                .padding(.horizontal, 4)
                .padding(.top, 7)

            PlayerRepeatChipRow(song: song, commentCount: commentCount)
        }
        .padding(.horizontal, 20)
    }
}
