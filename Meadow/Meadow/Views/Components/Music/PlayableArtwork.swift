import SwiftUI

/// A large cover that plays and pauses the song's preview from its centre.
///
/// For screens about one song, where the cover is the obvious thing to touch.
/// The control is a glass disc so it reads over any artwork, light or dark;
/// a song with no preview shows the cover alone rather than a dead button.
struct PlayableArtwork: View {
    var track: MusicTrack
    var size: CGFloat = 240
    var cornerRadius: CGFloat = 24

    @Environment(AppModel.self) private var model

    private var isPlaying: Bool { model.player.isCurrent(track) && model.player.isPlaying }
    private var isLoading: Bool { model.player.isLoading(track) }

    var body: some View {
        ArtworkView(url: track.artworkURL, size: size, cornerRadius: cornerRadius)
            .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
            .overlay {
                if track.previewURL != nil { control }
            }
    }

    private var control: some View {
        Button {
            model.player.toggle(track)
        } label: {
            Group {
                if isLoading {
                    ProgressView().controlSize(.regular).tint(.white)
                } else {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        // Optical centre: a play triangle looks left-heavy
                        // when centred on its bounding box.
                        .offset(x: isPlaying ? 0 : 2)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .frame(width: 64, height: 64)
            .glassEffect(.regular.interactive(), in: Circle())
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Pause preview" : "Play preview")
        .accessibilityValue("\(track.title) by \(track.artistName)")
    }
}
