import SwiftUI

/// Cover, title, artist and play — the row the card and the full panel share.
///
/// At full screen it becomes the hero (Figma `80:8726`): a large cover, the
/// title and artist centred under it, and a larger play button below. There
/// is no switch between the two. Every piece is placed from `expansion`, so
/// mid-drag the cover is part-grown and the titles part-way to the centre,
/// and the layout follows the finger the way the panel's size does.
struct PlayerTrackRow: View {
    var track: MusicTrack
    var seed: Seed?
    /// The profile song behind the track, so play keeps it, as `seed` does.
    var repeatSong: RepeatSong?
    /// Where the play button sits against the 59pt cover. Figma centres it in
    /// the card and pins it to the top in the full panel.
    var buttonAlignment: VerticalAlignment = .center
    /// 0 is the row, 1 the hero. Only the expanded panel goes past 0.
    var expansion: CGFloat = 0

    @Environment(AppModel.self) private var model
    @Environment(\.playerStaging) private var staging
    /// Natural widths of the two lines, so they can travel from left-aligned
    /// to centred without switching alignment.
    @State private var titleWidth: CGFloat = 0
    @State private var artistWidth: CGFloat = 0

    private enum Metric {
        static let rowCover: CGFloat = 59
        static let heroCover: CGFloat = 171
        static let coverToText: CGFloat = 16
        static let titleHeight: CGFloat = 22
        static let artistHeight: CGFloat = 18
        static let lineGap: CGFloat = 4
        static let textToPlay: CGFloat = 9
        static let rowPlay: CGFloat = 40
        static let heroPlay: CGFloat = 58
        static let rowPlayGap: CGFloat = 8
        static var textHeight: CGFloat { titleHeight + lineGap + artistHeight }
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    var body: some View {
        let t = min(max(expansion, 0), 1)
        // A staged panel has no audio but keeps the button: its absence is the
        // first thing anyone who has seen the real one would notice.
        let playable = staging != nil || model.canPlay(track)
        let heroHeight = Metric.heroCover + Metric.coverToText + Metric.textHeight
            + (playable ? Metric.textToPlay + Metric.heroPlay : 0)

        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: lerp(Metric.rowCover, heroHeight, t))
            .overlay(alignment: .topLeading) {
                GeometryReader { geo in
                    pieces(width: geo.size.width, t: t, playable: playable)
                }
            }
            .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func pieces(width w: CGFloat, t: CGFloat, playable: Bool) -> some View {
        let cover = lerp(Metric.rowCover, Metric.heroCover, t)

        // Row: text beside the cover, centred on it. Hero: under the cover.
        let rowTextX = Metric.rowCover + Metric.coverToText
        let rowTextRoom = max(w - rowTextX - (playable ? Metric.rowPlayGap + Metric.rowPlay : 0), 0)
        let rowTextY = (Metric.rowCover - Metric.textHeight) / 2
        let heroTextY = Metric.heroCover + Metric.coverToText

        let titleW = lerp(min(titleWidth, rowTextRoom), min(titleWidth, w), t)
        let artistW = lerp(min(artistWidth, rowTextRoom), min(artistWidth, w), t)
        let textY = lerp(rowTextY, heroTextY, t)

        let play = lerp(Metric.rowPlay, Metric.heroPlay, t)
        let rowPlayY = buttonAlignment == .top ? 0 : (Metric.rowCover - Metric.rowPlay) / 2
        let heroPlayY = heroTextY + Metric.textHeight + Metric.textToPlay

        ZStack(alignment: .topLeading) {
            // Drawn once at the hero size and scaled down, so the cover is
            // decoded once rather than at every size a drag passes through;
            // the radius is counter-scaled so it stays 8pt on screen.
            ArtworkView(url: track.artworkURL, size: Metric.heroCover, cornerRadius: 0)
                .clipShape(RoundedRectangle(cornerRadius: 8 * Metric.heroCover / cover,
                                            style: .continuous))
                .scaleEffect(cover / Metric.heroCover, anchor: .topLeading)
                .frame(width: cover, height: cover, alignment: .topLeading)
                // Two shadows, as drawn: a tight one for the edge and a
                // softer, lower one for the lift off the panel.
                .shadow(color: .black.opacity(0.45), radius: 4.5, y: 2)
                .shadow(color: .black.opacity(0.25), radius: 5, y: 4)
                .offset(x: lerp(0, (w - Metric.heroCover) / 2, t))
                .accessibilityHidden(true)

            line(track.title, size: 18, weight: .semibold, opacity: 1, width: $titleWidth)
                .frame(width: titleW, height: Metric.titleHeight, alignment: .leading)
                .offset(x: lerp(rowTextX, (w - titleW) / 2, t), y: textY)

            line(track.artistName, size: 15, weight: .regular, opacity: 0.4, width: $artistWidth)
                .frame(width: artistW, height: Metric.artistHeight, alignment: .leading)
                .offset(x: lerp(rowTextX, (w - artistW) / 2, t),
                        y: textY + Metric.titleHeight + Metric.lineGap)

            if playable {
                PlayerPlayButton(track: track, seed: seed, repeatSong: repeatSong, size: play)
                    // Drawn, not live: a tap would hand a fixture with no
                    // preview to the real audio player.
                    .allowsHitTesting(staging == nil)
                    .offset(x: lerp(w - Metric.rowPlay, (w - Metric.heroPlay) / 2, t),
                            y: lerp(rowPlayY, heroPlayY, t))
            }
        }
    }

    /// One line of text, truncated to whatever width it is given, reporting
    /// the width it would like so the layout can centre it.
    private func line(_ text: String, size: CGFloat, weight: Font.Weight,
                      opacity: Double, width: Binding<CGFloat>) -> some View {
        Text(text)
            .font(.system(size: size, weight: weight))
            .tracking(-0.165)
            .foregroundStyle(.white.opacity(opacity))
            .lineLimit(1)
            .background {
                Text(text)
                    .font(.system(size: size, weight: weight))
                    .tracking(-0.165)
                    .fixedSize()
                    .hidden()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width.wrappedValue = $0 }
            }
    }
}

/// The glass play button: 40pt in the rows, 58pt in the expanded hero.
///
/// Not `TrackPlayButton`: that one is an accent-green symbol for rows on the
/// page. This sits on the player's own dark wash, where the design wants a
/// glass disc with a white glyph. Same transport calls, same three states.
///
/// For the Music app's own song it is a remote instead: it plays and pauses
/// the Music app rather than a preview of the same song.
struct PlayerPlayButton: View {
    var track: MusicTrack
    var seed: Seed?
    /// The profile song behind the track, so play keeps it, as `seed` does.
    var repeatSong: RepeatSong?
    var size: CGFloat = 40

    @Environment(AppModel.self) private var model

    /// Glyphs grow with the disc, from Figma's 22pt play at 40.
    private var scale: CGFloat { size / 40 }

    private var isAppleMusic: Bool { model.appleMusicTrack?.id == track.id }
    private var isLoading: Bool { !isAppleMusic && model.player.isLoading(track) }
    private var isPlayingThis: Bool {
        isAppleMusic ? model.systemMusic.current?.isPlaying == true
            : model.player.isCurrent(track) && model.player.isPlaying
    }

    var body: some View {
        Button {
            if isAppleMusic {
                model.systemMusic.toggle()
            } else {
                model.player.toggle(track, from: seed, repeatSong: repeatSong)
            }
        } label: {
            ZStack {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                } else if isPlayingThis {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 18 * scale, weight: .semibold))
                } else {
                    // Nudged right: a triangle's visual centre is left of its
                    // box's, and Figma pads the slot by the same 1pt.
                    Image(.playSharp)
                        .resizable()
                        .frame(width: 22 * scale, height: 22 * scale)
                        .offset(x: scale)
                }
            }
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular, in: .circle)
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "Loading" : isPlayingThis ? "Pause" : "Play")
    }
}
