import SwiftUI

/// The player's glass at its live size, and the three layers inside it.
///
/// The one view that reads the drag. `SeedPlayerView` builds the layers once,
/// each laid out at its own resting size, and hands them over; a frame of a
/// drag re-evaluates only this view. The layers are moved and faded here, never
/// re-laid out: the glass frame is the only thing whose size follows the
/// finger, and the wash behind it is drawn once and scaled.
///
/// Each layer is keyed to how far the live height has travelled between two
/// resting sizes: the pill fades over the first half of the way to the card,
/// the card fades in over the last two thirds, and the same between the card
/// and the page. At each resting size exactly one layer is fully visible.
/// Only the committed size takes touches, so a layer fading in cannot be
/// tapped half-drawn.
struct PlayerPanel<Pill: View, Card: View, Page: View>: View {
    var travel: PlayerTravel
    var detent: SeedPlayer.Detent
    /// The tallest the panel can be dragged: the page, or a little past the
    /// card when there is no page, so a flick gives rather than stops dead.
    var limit: CGFloat
    /// Whether the card is the smallest size, with no pill under it: dragged
    /// below it, it slides away instead of shrinking.
    var sinks: Bool
    var palette: ArtworkPalette
    var drag: PlayerDrag
    /// The status bar, which the page runs under and the grabber clears.
    var topInset: CGFloat
    var glass: Namespace.ID
    var close: () -> Void
    @ViewBuilder var pill: Pill
    @ViewBuilder var card: Card
    @ViewBuilder var page: Page

    @Environment(\.scenePhase) private var scenePhase

    /// The one size the wash is drawn at, a little over the largest phone's
    /// screen so it is only ever scaled down.
    private static var base: Color { Color(red: 0x0F / 255, green: 0x0F / 255, blue: 0x12 / 255) }

    private nonisolated static var washSize: CGSize { CGSize(width: 440, height: 960) }

    var body: some View {
        let raw = travel.height(at: detent) + drag.offset
        let shape = travel.shape(height: min(max(raw, sinks ? travel.card.height : travel.pill.height), limit))
        // Dragged below a card with no music under it, the panel slides away
        // rather than shrinking into a pill that is not there.
        let sink = sinks ? max(travel.card.height - raw, 0) : 0
        // At the pill the accessory is the player; this only shows once it
        // grows, by a tap or a drag up from the accessory.
        let shown = detent > .pill || drag.offset > 0

        ZStack(alignment: .topLeading) {
            Color.clear
            // The container lives *outside* the conditional, on purpose: a
            // `glassEffectTransition` only runs if its container outlives the
            // glass child. Inside the `if`, both appeared in the same frame and
            // SwiftUI fell back to a plain fade.
            GlassEffectContainer(spacing: 12) {
                if detent != .hidden {
                    surface(shape)
                        .glassEffect(.regular, in: Self.outline(shape))
                        .glassEffectID("seed-player", in: glass)
                        // The glass forming into existence, rather than a fade.
                        .glassEffectTransition(.materialize)
                        // Outside the glass, not just the content: glass
                        // resolved in light mode brightens toward white, and
                        // that washed the cover's colours to grey.
                        .environment(\.colorScheme, .dark)
                        .accessibilityAction(named: "Close", close)
                }
            }
            .offset(x: shape.frame.minX, y: shape.frame.minY + sink)
        }
        .opacity(shown ? max(0.3, 1 - sink / 120) : 0)
        .allowsHitTesting(detent > .pill)
        // Invisible at the pill, where the accessory is the player: left in
        // the tree it gave VoiceOver a second set of the same controls.
        .accessibilityHidden(!shown)
    }

    private static func outline(_ shape: PlayerTravel.Shape) -> some Shape {
        RoundedRectangle(cornerRadius: shape.cornerRadius, style: .continuous)
    }

    /// Glass, then the cover's colours, then a black dimming layer, then the
    /// layers. Strengths live in `NowPlayingWash`.
    ///
    /// An overlay on the panel's own rectangle rather than a frame around the
    /// layers, so they can never size the panel: each is laid out at its own
    /// resting size, wider or taller than the panel mid-drag, and clipped.
    private func surface(_ shape: PlayerTravel.Shape) -> some View {
        Color.clear
            .frame(width: shape.frame.width, height: shape.frame.height)
            // Player text follows Dynamic Type up to AX2; past that the page
            // has no room left for the thread.
            .overlay(alignment: .top) { layers(shape).dynamicTypeSize(...DynamicTypeSize.accessibility2) }
            .background { wash }
            .clipShape(Self.outline(shape))
    }

    private func layers(_ shape: PlayerTravel.Shape) -> some View {
        let pillOpacity = 1 - Self.ramp(shape.toCard, from: 0, to: 0.5)
        let cardOpacity = shape.toPage > 0 ? 1 - Self.ramp(shape.toPage, from: 0, to: 0.5)
            : Self.ramp(shape.toCard, from: 0.3, to: 1)
        let pageOpacity = Self.ramp(shape.toPage, from: 0.2, to: 1)

        return ZStack(alignment: .top) {
            if pillOpacity > 0 {
                pill
                    .frame(width: travel.pill.width, height: travel.pill.height)
                    .opacity(pillOpacity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            card
                .frame(width: travel.card.width, height: travel.card.height, alignment: .top)
                .opacity(cardOpacity)
                .allowsHitTesting(detent == .card)
                .accessibilityHidden(detent != .card)
            page
                .frame(width: travel.page.width, height: travel.page.height, alignment: .top)
                .opacity(pageOpacity)
                .allowsHitTesting(detent == .page)
                .accessibilityHidden(detent != .page)
            grabber
                // Figma `290:414`: 5pt under the status bar on the page.
                .offset(y: (topInset - 1.5) * shape.toPage)
                .opacity(max(cardOpacity, pageOpacity))
        }
    }

    /// Held still while a finger is on the panel. The wash steps at 30 fps and
    /// the panel follows the finger at the display's rate; both at once reads
    /// as judder. Drawn at one fixed size and scaled to the panel's: resized,
    /// the mesh was re-rasterised on every frame the panel changed size.
    private var wash: some View {
        ZStack {
            // Figma's near-black base under the cover's colours (`290:204`),
            // so the panel stays dark however pale the cover.
            Self.base
            Color.clear
                .overlay(alignment: .topLeading) {
                    LavaLampBackground(palette: palette,
                                       isAnimating: detent > .pill && scenePhase == .active && drag.offset == 0)
                        .frame(width: Self.washSize.width, height: Self.washSize.height)
                }
                .visualEffect { content, proxy in
                    content.scaleEffect(x: proxy.size.width / Self.washSize.width,
                                        y: proxy.size.height / Self.washSize.height,
                                        anchor: .topLeading)
                }
                .opacity(NowPlayingWash.opacity)
            Color.black.opacity(NowPlayingWash.dimming)
        }
    }

    /// A sheet grabber (Figma `290:207`), 36×5, 6.5pt from the top. It used
    /// to be a 144pt bar, which read as the home indicator.
    private var grabber: some View {
        Capsule()
            .fill(.white.opacity(0.45))
            .frame(width: 36, height: 5)
            .padding(.top, 6.5)
            .accessibilityHidden(true)
    }

    private static func ramp(_ value: CGFloat, from start: CGFloat, to end: CGFloat) -> Double {
        Double(min(max((value - start) / (end - start), 0), 1))
    }
}
