import SwiftUI

/// The pill's content (Figma `282:24`): cover, title and artist, play.
///
/// It sits in the system's accessory glass and follows the app's appearance,
/// as the tab bar does: primary and secondary labels, a bare play glyph (a
/// glass disc inside the glass bar would be glass on glass). The cover is a
/// rounded square, the same cover that grows into the card's.
///
/// Inline, in the minimized tab bar, the slot is shorter and narrower: a
/// smaller cover, the title alone, play, and no plant leaf.
///
/// The accessory has a fixed height, so its text stops growing at xxLarge;
/// past that, a long press shows the title in the Large Content Viewer.
struct PlayerPillContent: View {
    var track: MusicTrack?
    /// The seed behind the music, if there is one, so play can keep it.
    var seed: Seed?
    /// The profile song behind the music, if that is where it came from.
    var repeatSong: RepeatSong?
    /// Nothing is planted behind this track — it was auditioned from search.
    var isPreviewOnly: Bool
    /// Set for a Music app song you have not planted: a leaf on the pill
    /// itself, so planting what you are listening to is one tap.
    var plant: (() -> Void)?
    var isInline = false

    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: isInline ? 10 : 12) {
            ArtworkView(url: track?.artworkURL, size: isInline ? 30 : 36, cornerRadius: isInline ? 6 : 7)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(track?.title ?? "Nothing playing")
                    .scaledFont(15, weight: .semibold, relativeTo: .subheadline)
                    .tracking(-0.2)
                    .foregroundStyle(.primary)
                if !isInline {
                    Text(subtitle)
                        .scaledFont(13, relativeTo: .footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            if let plant, !isInline {
                Button(action: plant) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.meadowGreen)
                        .frame(width: 40, height: 40)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Plant this song")
            }

            if let track, model.canPlay(track) {
                PlayerPlayButton(track: track, seed: seed, repeatSong: repeatSong, size: 40, style: .bare)
            }
        }
        // The accessory gives the content no inset from its capsule's ends, and
        // a cover flush with the curve had its corners cut off. Inset by what
        // the glass leaves above and below it (48pt around 36, 46 around 30),
        // so the cover sits as far from every edge, as Apple Music's does.
        .padding(.leading, isInline ? 8 : 6)
        .padding(.trailing, isInline ? 2 : 0)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityShowsLargeContentViewer {
            Label(track?.title ?? "Nothing playing", systemImage: "music.note")
        }
    }

    private var subtitle: String {
        guard let track else { return "" }
        return isPreviewOnly ? "\(track.artistName) · preview" : track.artistName
    }
}
