import SwiftUI

/// The seed panel as the app opens it from a pin: the player's card size,
/// docked at the bottom with the map and the pin still in view above it.
///
/// Not a mock. The content is `PlayerCardContent` itself — the track row, the
/// progress bar and the stat row — and the surface is the same glass, cover
/// wash and corner the player draws at its card size. It used to be a sheet of
/// its own, with big artwork, stat tiles and a full-width Collect, which
/// showed people a screen the app does not have.
///
/// What keeps it in the tour is `PlayerStaging`: the verdict is always
/// "collectable", the distance is a fixed walk, and the controls that would
/// reach for audio or the Music app are drawn but inert. Collect is the one
/// live control, and it moves the tour on.
struct TourPlayerPanel: View {
    var seed: Seed
    var onCollect: () -> Void

    /// Local copies, so the heart and the collect answer like the real ones
    /// without anything reaching `AppModel`.
    @State private var shown: Seed
    @State private var collected = false
    @State private var palette = ArtworkPalette.fallback

    /// The player's card size and margins, as `SeedPlayerView` lays them out.
    /// The height is a minimum: larger text grows it.
    private let height: CGFloat = 186
    private let corner: CGFloat = 20
    private let sideMargin: CGFloat = 17.5

    init(seed: Seed, onCollect: @escaping () -> Void) {
        self.seed = seed
        self.onCollect = onCollect
        _shown = State(initialValue: seed)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)

        PlayerCardContent(seed: shown,
                          // A song caught part-way through, as Figma draws it,
                          // so the bar reads as a bar rather than a hairline.
                          stagedProgress: (elapsed: 13, duration: 167),
                          toggleLike: toggleLike,
                          collect: collect)
            .padding(.top, 28.5)
            .padding(.bottom, 14.5)
            .frame(maxWidth: .infinity)
            // Grows with larger text, as the player's card does, rather than
            // clipping the chip row and the Collect the tour waits on.
            .frame(minHeight: height, alignment: .top)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .overlay(alignment: .top) { grabber }
            .background {
                LavaLampBackground(palette: palette)
                    .opacity(NowPlayingWash.opacity)
                Color.black.opacity(NowPlayingWash.dimming)
            }
            .clipShape(shape)
            .glassEffect(.regular, in: shape)
            // The player is dark in either appearance: its type is white by
            // design. See `SeedPlayerView.surface`.
            .environment(\.colorScheme, .dark)
            .environment(\.playerStaging,
                         PlayerStaging(reach: collected ? .alreadyCollected : .collectable,
                                       distance: "18 m",
                                       // Figma draws it, but at 402pt the row
                                       // cannot hold it beside a Collect chip:
                                       // the counts squeezed to "…" and then
                                       // Collect did. Collect is the point, so
                                       // the chip that leads nowhere goes.
                                       showsAppleMusic: false))
            .padding(.horizontal, sideMargin)
            .sensoryFeedback(.success, trigger: collected)
            .onChange(of: seed.track.artworkURL, initial: true) { _, url in
                if let hit = ArtworkPaletteStore.shared.cached(url) { palette = hit }
            }
            .task(id: seed.track.artworkURL) {
                palette = await ArtworkPaletteStore.shared.palette(for: seed.track.artworkURL)
            }
    }

    /// The player's 36pt grabber. It promises a drag the panel does answer:
    /// the tour's swipe moves on or back from here.
    private var grabber: some View {
        Capsule()
            .fill(.white.opacity(0.45))
            .frame(width: 36, height: 5)
            .padding(.top, 6.5)
            .accessibilityHidden(true)
    }

    private func toggleLike() {
        shown.isLikedByMe.toggle()
        shown.likeCount = max(0, shown.likeCount + (shown.isLikedByMe ? 1 : -1))
    }

    /// What a real collect looks like from the panel — the chip turning back
    /// into a pickups count one higher, and the success tap — held just long
    /// enough to be seen before the tour moves on.
    private func collect() async {
        withAnimation(Meadow.Motion.enter(0.2)) {
            collected = true
            shown.pickUpCount += 1
            shown.isCollectedByMe = true
        }
        try? await Task.sleep(for: .milliseconds(650))
        onCollect()
    }
}
