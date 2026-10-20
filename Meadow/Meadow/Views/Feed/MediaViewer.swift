import AVKit
import SwiftUI

/// Full-screen media, the way every feed does it: black ground, swipe between
/// attachments, pinch a photo, drag down to leave.
///
/// One viewer for photos and video rather than two, because a post can mix
/// them and paging between a photo and a clip must not change how dismissal
/// works halfway through.
struct MediaViewer: View {
    var media: [PostMedia]
    @State var index: Int

    @Environment(\.dismiss) private var dismiss
    /// Drag-to-dismiss progress. The background fades with it, so letting go
    /// early reads as "not yet" rather than as nothing having happened.
    @State private var dragOffset: CGSize = .zero

    private var dismissProgress: CGFloat {
        min(abs(dragOffset.height) / 260, 1)
    }

    var body: some View {
        ZStack {
            Color.black
                .opacity(1 - Double(dismissProgress) * 0.6)
                .ignoresSafeArea()

            TabView(selection: $index) {
                ForEach(Array(media.enumerated()), id: \.element.id) { position, item in
                    page(item)
                        .tag(position)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: media.count > 1 ? .automatic : .never))
            .offset(dragOffset)
            .scaleEffect(1 - dismissProgress * 0.12)
        }
        .overlay(alignment: .topTrailing) { closeButton }
        .overlay(alignment: .top) { counter }
        .statusBarHidden()
        .gesture(dismissGesture)
        .animation(.interactiveSpring(response: 0.32, dampingFraction: 0.86), value: dragOffset)
    }

    @ViewBuilder
    private func page(_ item: PostMedia) -> some View {
        if item.kind == .video, let url = ProfileMediaFiles.resolve(item.videoURL) {
            // Only the page you are looking at plays. Paging away from a clip
            // that keeps talking is the thing people reach for the lock button
            // over.
            FullScreenVideo(url: url, isCurrent: media[safe: index]?.id == item.id)
        } else {
            ZoomableImage(url: item.url)
        }
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(12)
                .background(.black.opacity(0.45), in: Circle())
        }
        .padding(16)
        .opacity(1 - Double(dismissProgress))
        .accessibilityLabel("Close")
    }

    @ViewBuilder
    private var counter: some View {
        if media.count > 1 {
            Text("\(index + 1) of \(media.count)")
                .font(.footnote.weight(.medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.black.opacity(0.4), in: Capsule())
                .padding(.top, 16)
                .opacity(1 - Double(dismissProgress))
                .accessibilityHidden(true)
        }
    }

    /// Vertical only, and only past a threshold, so it cannot fight the page
    /// view's horizontal swipe or a pinch on the photo underneath.
    private var dismissGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard abs(value.translation.height) > abs(value.translation.width) else { return }
                dragOffset = CGSize(width: value.translation.width * 0.3,
                                    height: value.translation.height)
            }
            .onEnded { value in
                // Velocity counts as well as distance: a quick flick should
                // close it without having to drag a third of the screen.
                let flung = abs(value.predictedEndTranslation.height) > 420
                if abs(value.translation.height) > 140 || flung {
                    dismiss()
                } else {
                    dragOffset = .zero
                }
            }
    }
}

/// A photo you can pinch into.
private struct ZoomableImage: View {
    var url: URL

    @State private var image: UIImage?
    /// The download failed or timed out; a spinner here would never stop.
    @State private var failed = false
    @State private var scale: CGFloat = 1
    @State private var committedScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var committedOffset: CGSize = .zero

    private static let maxScale: CGFloat = 4

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(scale)
                        .offset(offset)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .gesture(magnify)
                        // Panning only exists once zoomed in, or it would take
                        // the swipe that pages between attachments.
                        .simultaneousGesture(scale > 1 ? pan : nil)
                        .onTapGesture(count: 2) { toggleZoom() }
                } else if failed {
                    Label("Couldn't load this picture", systemImage: "wifi.exclamationmark")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                } else {
                    ProgressView().tint(.white)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .task(id: url) {
            guard let resolved = ProfileMediaFiles.resolve(url) ?? (url.isFileURL ? nil : url) else {
                failed = true
                return
            }
            // Full resolution here, unlike the grid: this is the screen where
            // somebody is looking for detail.
            image = await ArtworkStore.shared.image(for: resolved, maxPixel: 3000)
            failed = image == nil && !Task.isCancelled
        }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(max(committedScale * value.magnification, 1), Self.maxScale)
            }
            .onEnded { _ in
                committedScale = scale
                if scale <= 1 { resetPan() }
            }
    }

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(width: committedOffset.width + value.translation.width,
                                height: committedOffset.height + value.translation.height)
            }
            .onEnded { _ in committedOffset = offset }
    }

    private func toggleZoom() {
        withAnimation(.snappy(duration: 0.25)) {
            if scale > 1 {
                scale = 1
                committedScale = 1
                resetPan()
            } else {
                scale = 2.5
                committedScale = 2.5
            }
        }
    }

    private func resetPan() {
        offset = .zero
        committedOffset = .zero
    }
}

/// Video in the viewer: audible, with controls, and paused the moment you page
/// away from it.
private struct FullScreenVideo: View {
    var url: URL
    var isCurrent: Bool

    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if let player {
                VideoPlayer(player: player)
            } else {
                ProgressView().tint(.white)
            }
        }
        .task(id: url) {
            let player = AVPlayer(url: url)
            // Sound on. The feed plays muted; opening one full screen is the
            // deliberate act that asks for audio, and a player that stays
            // silent here reads as broken.
            player.isMuted = false
            self.player = player
            if isCurrent { player.play() }
        }
        .onChange(of: isCurrent) { _, current in
            if current { player?.play() } else { player?.pause() }
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}

extension Array {
    /// Index that returns nil rather than trapping. Paging state and content
    /// can disagree for a frame during a transition.
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
