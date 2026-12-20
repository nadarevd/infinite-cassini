import SwiftUI

/// Cover, title, artist and play: the card's row, or the page's hero.
///
/// Row (Figma `290:203`): a 59pt cover, title 18 semibold and artist beside
/// it, play on the right. Hero (Figma `290:399`): a 220pt cover, title 22
/// semibold and artist centred under it, a 58pt play below. Separate layouts:
/// the card and the page are separate layers that crossfade, each laid out
/// once at its own size. Titles truncate at the tail and take one more line
/// at accessibility sizes.
struct PlayerTrackRow: View {
    var track: MusicTrack
    var seed: Seed?
    /// The profile song behind the track, so play keeps it, as `seed` does.
    var repeatSong: RepeatSong?
    var isHero = false
    /// The hero's cover, from `PlayerPageMetrics`: smaller on short screens
    /// so the thread starts above the composer.
    /// Nil keeps 220, or 140 at accessibility sizes.
    var heroCover: CGFloat?

    @Environment(AppModel.self) private var model
    @Environment(\.playerStaging) private var staging
    @Environment(\.dynamicTypeSize) private var typeSize

    /// A staged panel has no audio but keeps the button: its absence is the
    /// first thing anyone who has seen the real one would notice. The Music
    /// app's song has its play in the transport row under the scrubber.
    private var playable: Bool {
        staging != nil || (model.canPlay(track) && !model.isAppleMusic(track))
    }

    private static let artistWhite = Color.white.opacity(0.55)

    var body: some View {
        Group {
            if isHero { hero } else { row }
        }
        .accessibilityElement(children: .contain)
    }

    private var row: some View {
        HStack(spacing: 16) {
            cover(59)
            VStack(alignment: .leading, spacing: 4) {
                Text(track.title)
                    .scaledFont(18, weight: .semibold, relativeTo: .headline)
                    .tracking(-0.165)
                    .foregroundStyle(.white)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    .fixedSize(horizontal: false, vertical: true)
                Text(track.artistName)
                    .scaledFont(15, relativeTo: .subheadline)
                    .foregroundStyle(Self.artistWhite)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if playable { play(40) }
        }
    }

    private var hero: some View {
        VStack(spacing: 18) {
            cover(heroCover ?? (typeSize.isAccessibilitySize ? 140 : 220))
            VStack(spacing: 4) {
                Text(track.title)
                    .scaledFont(22, weight: .semibold, relativeTo: .title2)
                    .tracking(-0.26)
                    .foregroundStyle(.white)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(track.artistName)
                    .scaledFont(17, relativeTo: .body)
                    .foregroundStyle(Self.artistWhite)
                    .lineLimit(1)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            if playable { play(58) }
        }
    }

    /// Two shadows, as drawn: a tight one for the edge and a softer, lower one
    /// for the lift off the panel.
    private func cover(_ size: CGFloat) -> some View {
        SongArtwork(track: track, size: size, cornerRadius: 8)
            .shadow(color: .black.opacity(0.45), radius: 4.5, y: 2)
            .shadow(color: .black.opacity(0.25), radius: 5, y: 4)
            .accessibilityHidden(true)
    }

    private func play(_ size: CGFloat) -> some View {
        PlayerPlayButton(track: track, seed: seed, repeatSong: repeatSong, size: size, style: .veil)
            // Drawn, not live: a tap would hand a fixture with no preview to
            // the real audio player.
            .allowsHitTesting(staging == nil)
    }
}

/// The player's play button.
///
/// Never a glass disc: the player is glass already, and glass inside glass
/// reads as two layers. On the card and the page it sits on the chips' veil;
/// in the pill, inside the system's own glass, it is a bare glyph.
///
/// For the Music app's own song it is a remote instead: it plays and pauses
/// the Music app rather than a preview of the same song.
struct PlayerPlayButton: View {
    enum Style { case bare, veil }

    var track: MusicTrack
    var seed: Seed?
    /// The profile song behind the track, so play keeps it, as `seed` does.
    var repeatSong: RepeatSong?
    var size: CGFloat = 40
    var style: Style = .veil
    /// A touch target larger than the drawn button, for the pill, where the
    /// controls sit edge to edge at 44pt.
    var hitSize: CGFloat? = nil

    @Environment(AppModel.self) private var model

    /// Glyphs grow with the button, from Figma's 22pt play at 40.
    private var scale: CGFloat { size / 40 }

    private var isAppleMusic: Bool { model.isAppleMusic(track) }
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
            .frame(width: size, height: size)
            .background {
                if style == .veil {
                    Circle().fill(PlayerChip.fill)
                        .overlay(Circle().strokeBorder(PlayerChip.edge, lineWidth: 0.5))
                }
            }
            .frame(width: max(size, hitSize ?? 0), height: max(size, hitSize ?? 0))
            .contentShape(hitSize == nil ? AnyShape(.circle) : AnyShape(.rect))
        }
        .buttonStyle(.plain)
        .foregroundStyle(style == .veil ? Color.white : Color.primary)
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "Loading" : isPlayingThis ? "Pause" : "Play")
    }
}
