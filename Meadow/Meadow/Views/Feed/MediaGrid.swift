import SwiftUI

/// Attached media, laid out the way every feed lays it out.
///
/// One fills the width at its own aspect ratio; two split it; three put one
/// tall beside two stacked; four make a square. The shapes are fixed rather
/// than derived from the images because the row has to reserve its height
/// *before* anything loads — a feed that reflows as pictures arrive is the most
/// jarring thing a feed can do, and it throws away the reader's scroll position
/// while they are reading.
struct MediaGrid: View {
    var media: [PostMedia]
    var onOpen: ((PostMedia) -> Void)?

    private static let spacing: CGFloat = 3
    private static let corner: CGFloat = 16

    var body: some View {
        Group {
            switch media.count {
            case 0: EmptyView()
            case 1: single(media[0])
            case 2: pair
            case 3: triple
            default: quad
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Self.corner, style: .continuous))
    }

    private func single(_ item: PostMedia) -> some View {
        tile(item)
            // Clamped: a very tall photo would otherwise push the whole post
            // off the screen and hide the thing it was posted with.
            .aspectRatio(min(max(item.aspectRatio, 0.8), 1.91), contentMode: .fit)
    }

    private var pair: some View {
        HStack(spacing: Self.spacing) {
            tile(media[0])
            tile(media[1])
        }
        .aspectRatio(1.6, contentMode: .fit)
    }

    private var triple: some View {
        HStack(spacing: Self.spacing) {
            tile(media[0])
            VStack(spacing: Self.spacing) {
                tile(media[1])
                tile(media[2])
            }
        }
        .aspectRatio(1.5, contentMode: .fit)
    }

    private var quad: some View {
        VStack(spacing: Self.spacing) {
            HStack(spacing: Self.spacing) {
                tile(media[0])
                tile(media[1])
            }
            HStack(spacing: Self.spacing) {
                tile(media[2])
                tile(media[3])
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func tile(_ item: PostMedia) -> some View {
        GeometryReader { geometry in
            MediaTile(item: item, side: max(geometry.size.width, geometry.size.height))
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
                .contentShape(.rect)
                .onTapGesture { onOpen?(item) }
        }
    }
}

/// One picture, decoded at the size it is drawn.
private struct MediaTile: View {
    var item: PostMedia
    var side: CGFloat

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color(.secondarySystemBackground)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            }
        }
        .overlay(alignment: .bottomLeading) { badge }
        .task(id: item.url) {
            // Re-based first. The app container's UUID changes between installs,
            // so an absolute file URL stored yesterday points nowhere today —
            // which is why profile photos go through the same resolve.
            guard let url = ProfileMediaFiles.resolve(item.url) ?? (item.url.isFileURL ? nil : item.url) else {
                return
            }
            let pixels = side * 2
            if let hit = ArtworkStore.shared.cached(url, maxPixel: pixels) {
                image = hit
            } else {
                image = await ArtworkStore.shared.image(for: url, maxPixel: pixels)
            }
        }
    }

    @ViewBuilder
    private var badge: some View {
        if let badge = item.kind.badge {
            Group {
                if item.kind.isBadgeSymbol {
                    Image(systemName: badge)
                } else {
                    Text(badge)
                }
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(.black.opacity(0.55), in: Capsule())
            .padding(8)
        }
    }
}
