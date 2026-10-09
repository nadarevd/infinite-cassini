import SwiftUI

/// One song in a list: cover, title, artist · album, and a preview button.
///
/// Tapping the row selects the song; the preview button only plays it. While
/// this song is the one previewing, its title takes the accent and a waveform
/// sits over the cover, so the playing row is findable at a glance.
struct TrackRow: View {
    var track: MusicTrack
    var onSelect: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.listInset) private var inset
    @Environment(\.dynamicTypeSize) private var typeSize

    static let coverSize: CGFloat = 52
    /// Where a divider under this row should start: past the cover.
    static func dividerInset(listInset: CGFloat) -> CGFloat { listInset + coverSize + 12 }

    private var isPreviewing: Bool { model.player.isCurrent(track) && model.player.isPlaying }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onSelect) {
                HStack(spacing: 12) {
                    cover
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(isPreviewing ? Color.accentColor : .primary)
                        Text(track.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    // One line truncates every title to the same first word at
                    // accessibility sizes, so rows could not be told apart.
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Plants this song here")

            PreviewButton(track: track)
        }
        .padding(.horizontal, inset)
        .padding(.vertical, 8)
    }

    private var cover: some View {
        ArtworkView(url: track.artworkURL, size: Self.coverSize, cornerRadius: 8)
            .overlay {
                if isPreviewing {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(.black.opacity(0.45))
                        .overlay {
                            Image(systemName: "waveform")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(.white)
                                .symbolEffect(.variableColor.iterative, isActive: true)
                        }
                        .transition(.opacity)
                }
            }
            .animation(Meadow.Motion.enter(), value: isPreviewing)
    }
}

/// The loading stand-in for a `TrackRow`, at exactly its size, so results
/// land without the list moving under the finger.
struct TrackRowSkeleton: View {
    @Environment(\.listInset) private var inset

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .frame(width: TrackRow.coverSize, height: TrackRow.coverSize)
            VStack(alignment: .leading, spacing: 8) {
                Capsule().frame(width: 170, height: 12)
                Capsule().frame(width: 110, height: 10)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color(.tertiarySystemFill))
        .padding(.horizontal, inset)
        .padding(.vertical, 8)
        .accessibilityHidden(true)
    }
}

extension MusicTrack {
    /// "Artist · Album", or just the artist when the album is unknown.
    var subtitle: String {
        [artistName, albumName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
