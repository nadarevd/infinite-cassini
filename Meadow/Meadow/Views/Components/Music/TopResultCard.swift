import SwiftUI

/// The best match for a search, promoted above the list so the common case is
/// a single tap: a larger cover, the title, the artist, and a genre chip.
struct TopResultCard: View {
    var track: MusicTrack
    var onSelect: () -> Void

    @Environment(\.listInset) private var inset
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onSelect) {
                HStack(spacing: 14) {
                    ArtworkView(url: track.artworkURL, size: 76, cornerRadius: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.headline)
                        Text(track.artistName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let genre = track.genre {
                            Text(genre)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color(.tertiarySystemFill), in: Capsule())
                                .padding(.top, 6)
                        }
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
            .accessibilityLabel("Top result: \(track.title) by \(track.artistName)")
            .accessibilityHint("Plants this song here")

            PreviewButton(track: track, diameter: 44)
        }
        // Open, like the rows under it. A boxed card made the best match read
        // as a different kind of thing from the songs that follow it.
        .padding(.horizontal, inset)
    }
}
