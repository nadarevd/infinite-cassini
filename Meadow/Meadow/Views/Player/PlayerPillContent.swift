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
/// For the Music app's song, above the bar, play gains back and next
/// (`PillTransport` decides how many fit). Buttons take their own taps, so
/// pressing one never also opens the card the pill's tap opens.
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
    /// The pill's own width, for what fits beside the title.
    @State private var width: CGFloat = 0

    /// Above the bar, the Music app's song gets back and next around play.
    /// Previews and seeds keep their lone play, and inline there is room for
    /// play alone.
    private var transport: [PillTransport.Control]? {
        guard !isInline, model.isAppleMusic(track) else { return nil }
        // Before the first layout, the slot's last known width, so back and
        // next do not pop in a frame late.
        let measured = width > 0 ? width : model.seedPlayer.accessory?.frame.width ?? 0
        return PillTransport.controls(width: measured, hasPlant: plant != nil)
    }

    var body: some View {
        let transport = transport
        HStack(spacing: transport == nil ? (isInline ? 10 : 12) : PillTransport.spacing) {
            SongArtwork(track: track, size: isInline ? 26 : 32, cornerRadius: isInline ? 8 : 9)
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
                        .frame(width: transport == nil ? 40 : PillTransport.target,
                               height: transport == nil ? 40 : PillTransport.target)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Plant this song")
            }

            if let transport, let track {
                // Edge to edge: each target is 44pt, and gaps between them
                // would only take room from the title.
                HStack(spacing: 0) {
                    if transport.contains(.back) {
                        PlayerSkipButton(direction: .backward, glyph: 15) { model.systemMusic.skipBack() }
                    }
                    PlayerPlayButton(track: track, seed: seed, repeatSong: repeatSong,
                                     size: 40, style: .bare, hitSize: PillTransport.target)
                    if transport.contains(.next) {
                        PlayerSkipButton(direction: .forward, glyph: 15) { model.systemMusic.skipToNext() }
                    }
                }
                .foregroundStyle(.primary)
            } else if let track, model.canPlay(track) {
                PlayerPlayButton(track: track, seed: seed, repeatSong: repeatSong, size: 40, style: .bare)
            }
        }
        // The accessory gives the content no inset from its capsule's ends, and
        // a cover near the curve had its corners touch it. Inset so the cover
        // clears the curve with the same air it has above and below
        // (48pt around 32, 46 around 26).
        .padding(.leading, isInline ? 11 : 10)
        .padding(.trailing, isInline ? 2 : 0)
        // The "Tinted pill" setting: the cover's colours, still, under the
        // content and inside the system's glass. Off, nothing is added.
        // The accessory insets our content about 6pt from its glass on every
        // side and clips what we draw to the glass's own shape, so the wash
        // reaches past the content and the glass trims it to its edge (seen
        // on an iPhone 17 Pro Max simulator); drawn to the content's bounds it
        // read as a smaller pill inside the pill.
        .background {
            if model.settings.tintedPill {
                PillTintBackground(url: model.artworkURL(for: track)).padding(-PillTint.glassBleed)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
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
