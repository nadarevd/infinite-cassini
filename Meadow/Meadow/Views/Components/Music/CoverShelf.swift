import SwiftUI

/// A titled, horizontally scrolling row of large covers.
///
/// The last tile is deliberately cut by the screen edge, which is what tells a
/// thumb there is more to the right. Renders nothing when empty, so a catalog
/// without a chart or a history simply has no shelf.
struct CoverShelf: View {
    var title: String
    var detail: String?
    var tracks: [MusicTrack]
    var onSelect: (MusicTrack) -> Void

    @Environment(\.listInset) private var inset

    var body: some View {
        if !tracks.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: title, detail: detail)
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(tracks) { track in
                            CoverTile(track: track) { onSelect(track) }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, inset, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
        }
    }
}

/// One shelf item: a 140pt cover with a preview button in its corner, and the
/// title and artist below.
struct CoverTile: View {
    var track: MusicTrack
    var onSelect: () -> Void

    static let size: CGFloat = 140

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: onSelect) {
                ArtworkView(url: track.artworkURL, size: Self.size, cornerRadius: 12)
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottomTrailing) {
                PreviewButton(track: track).padding(2)
            }

            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(track.title)
                        .font(.subheadline.weight(.semibold))
                    Text(track.artistName)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(width: Self.size, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(track.title) by \(track.artistName)")
    }
}
