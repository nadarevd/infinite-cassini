import SwiftUI

/// The collapsed player: round cover, title and artist, play.
///
/// Inline, in the minimized tab bar, the slot is about 30pt tall and two
/// thirds of the width: a smaller cover, the title alone and a smaller play,
/// and no plant leaf. Planting waits for the expanded pill or the card.
struct PlayerPillContent: View {
    var track: MusicTrack?
    /// The seed behind the music, if there is one, so play can keep it.
    var seed: Seed?
    /// The profile song behind the music, if that is where it came from.
    var repeatSong: RepeatSong? = nil
    /// Nothing is planted behind this track — it was auditioned from search.
    var isPreviewOnly: Bool
    /// Set for a Music app song you have not planted: a leaf on the pill
    /// itself, so planting what you are listening to is one tap and visible
    /// without first knowing the pill opens into a card.
    var plant: (() -> Void)? = nil
    var isInline = false

    @Environment(AppModel.self) private var model

    /// Figma's artist grey. Both lines are drawn `plusLighter`, so the grey
    /// adds to the wash underneath and takes on a little of the cover's colour
    /// instead of sitting on it as a flat label.
    private static let artistGrey = Color(red: 0x6E / 255, green: 0x6E / 255, blue: 0x6E / 255)

    var body: some View {
        HStack(spacing: isInline ? 8 : 14) {
            ArtworkView(url: track?.artworkURL, size: cover, cornerRadius: cover / 2)
                .accessibilityHidden(true)

            // 1pt apart, not Figma's 5: Figma sets both lines on a 12pt line
            // height, tighter than the fonts' own, and 1pt is what puts the
            // two baselines the same distance apart once SwiftUI uses the
            // natural height.
            VStack(alignment: .leading, spacing: 1) {
                Text(track?.title ?? "Nothing playing")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                if !isInline {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Self.artistGrey)
                }
            }
            .lineLimit(1)
            .blendMode(.plusLighter)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            if let plant, !isInline {
                Button(action: plant) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Theme.meadowGreen, in: .circle)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Plant this song")
            }

            if let track, model.canPlay(track) {
                PlayerPlayButton(track: track, seed: seed, repeatSong: repeatSong, size: isInline ? 30 : 40)
            }
        }
        .padding(.horizontal, isInline ? 6 : 10)
    }

    private var cover: CGFloat { isInline ? 26 : 38 }

    private var subtitle: String {
        guard let track else { return "" }
        return isPreviewOnly ? "\(track.artistName) · preview" : track.artistName
    }
}
