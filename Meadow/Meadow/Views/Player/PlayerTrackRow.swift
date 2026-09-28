import SwiftUI

/// Cover, title, artist and play — the row the card and the full panel share.
struct PlayerTrackRow: View {
    var track: MusicTrack
    var seed: Seed?
    /// Where the play button sits against the 59pt cover. Figma centres it in
    /// the card and pins it to the top in the full panel.
    var buttonAlignment: VerticalAlignment = .center

    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: buttonAlignment, spacing: 8) {
            HStack(spacing: 16) {
                ArtworkView(url: track.artworkURL, size: 59, cornerRadius: 8)
                    // Two shadows, as drawn: a tight one for the edge and a
                    // softer, lower one for the lift off the panel.
                    .shadow(color: .black.opacity(0.45), radius: 4.5, y: 2)
                    .shadow(color: .black.opacity(0.25), radius: 5, y: 4)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(track.artistName)
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.4))
                }
                .tracking(-0.165)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }

            if model.canPlay(track) {
                PlayerPlayButton(track: track, seed: seed)
            }
        }
    }
}

/// The 40pt glass play button.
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

    @Environment(AppModel.self) private var model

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
                model.player.toggle(track, from: seed)
            }
        } label: {
            ZStack {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                } else if isPlayingThis {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 18, weight: .semibold))
                } else {
                    // Nudged right: a triangle's visual centre is left of its
                    // box's, and Figma pads the slot by the same 1pt.
                    Image(.playSharp)
                        .resizable()
                        .frame(width: 22, height: 22)
                        .offset(x: 1)
                }
            }
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "Loading" : isPlayingThis ? "Pause" : "Play")
    }
}
