import SwiftUI

/// Plays or pauses a song's 30-second preview.
///
/// Deliberately its own control rather than the row's tap: auditioning a song
/// must never commit you to it. Shows a spinner while the preview fetches,
/// because the gap between tap and first note is a network round trip. Hidden
/// entirely when the track has no preview, so it never offers a dead button.
struct PreviewButton: View {
    var track: MusicTrack
    /// The visible circle. The tap target is never smaller than 44pt.
    var diameter: CGFloat = 36

    @Environment(AppModel.self) private var model

    private var isPlaying: Bool { model.player.isCurrent(track) && model.player.isPlaying }
    private var isLoading: Bool { model.player.isLoading(track) }

    var body: some View {
        if track.previewURL != nil {
            Button {
                model.player.toggle(track)
            } label: {
                glyph
                    .frame(width: diameter, height: diameter)
                    .background(Color(.tertiarySystemFill), in: Circle())
                    .frame(width: max(diameter, 44), height: max(diameter, 44))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "Pause preview" : "Play preview")
            .accessibilityValue("\(track.title) by \(track.artistName)")
        }
    }

    @ViewBuilder
    private var glyph: some View {
        if isLoading {
            ProgressView().controlSize(.small).tint(Color.accentColor)
        } else {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: diameter * 0.36, weight: .bold))
                .foregroundStyle(Color.accentColor)
                .contentTransition(.symbolEffect(.replace))
        }
    }
}
