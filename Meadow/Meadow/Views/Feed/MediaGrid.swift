import AVKit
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

    /// Which attachment is open full screen. Handled here rather than handed
    /// to `onOpen`, because every screen showing a grid would otherwise build
    /// the same viewer — and a feed where tapping a photo works on one screen
    /// and not another is worse than one where it never works.
    @State private var opened: PostMedia?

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
        .fullScreenCover(item: $opened) { item in
            // The whole set, opened at the one tapped, so paging works from
            // any attachment rather than only the first.
            MediaViewer(media: media, index: media.firstIndex(of: item) ?? 0)
        }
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
                .onTapGesture {
                    // `onOpen` still wins where a caller wants its own
                    // behaviour; nothing sets one today.
                    if let onOpen { onOpen(item) } else { opened = item }
                }
        }
    }
}

/// One picture, decoded at the size it is drawn.
private struct MediaTile: View {
    var item: PostMedia
    var side: CGFloat

    @State private var image: UIImage?
    @State private var isOnScreen = false

    private var playableVideo: URL? {
        // Re-based like the poster: a demo-world movie is a file URL that
        // points nowhere once the app container moves.
        item.kind == .video ? ProfileMediaFiles.resolve(item.videoURL) : nil
    }

    var body: some View {
        ZStack {
            Color(.secondarySystemBackground)
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            }
            // Over the poster, not instead of it: the still is what fills the
            // tile while the first frames arrive, so the row never flashes an
            // empty rectangle.
            if let playableVideo {
                InlineMutedVideo(url: playableVideo, isActive: isOnScreen)
            }
        }
        // Only what is genuinely on screen plays. A feed that keeps every clip
        // it has ever scrolled past decoding is a feed that flattens a battery
        // on a walk, which is the one thing this app cannot afford.
        .onScrollVisibilityChange(threshold: 0.55) { visible in
            isOnScreen = visible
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


/// A feed video: muted, looping, and playing only while it is on screen.
///
/// Muted because sound that starts on its own while somebody scrolls is the
/// single most resented behaviour a feed has. Tapping opens the viewer, and
/// that is where audio belongs — a deliberate act rather than an ambush.
private struct InlineMutedVideo: View {
    var url: URL
    var isActive: Bool

    @State private var player: AVPlayer?
    @State private var looper: Any?

    var body: some View {
        ZStack {
            if let player {
                VideoPlayerLayer(player: player)
                    // The controls belong to the full-screen viewer. Here the
                    // whole tile is one tap target, and a scrub bar under a
                    // thumbnail would only compete with it.
                    .allowsHitTesting(false)
            }
        }
        .task(id: url) { await prepare() }
        .onChange(of: isActive) { _, active in
            guard let player else { return }
            if active { player.play() } else { player.pause() }
        }
        .onDisappear {
            player?.pause()
            player = nil
            looper = nil
        }
    }

    private func prepare() async {
        let item = AVPlayerItem(url: url)
        // Empty: the looper queues its own copies of the template item, and a
        // player that already holds the template can leave a clip that never
        // starts.
        let player = AVQueuePlayer()
        player.isMuted = true
        // A feed clip that stops on its last frame looks like it failed. The
        // looper is held because AVPlayerLooper stops working the moment it is
        // deallocated, which is a genuinely puzzling way for this to break.
        looper = AVPlayerLooper(player: player, templateItem: item)
        self.player = player
        if isActive { player.play() }
    }
}

/// `AVPlayerLayer` without `VideoPlayer`'s chrome.
private struct VideoPlayerLayer: UIViewRepresentable {
    var player: AVPlayer

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {
        view.playerLayer.player = player
    }

    final class PlayerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
