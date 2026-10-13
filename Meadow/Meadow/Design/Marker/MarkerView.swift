import SwiftUI

/// One marker: skin + artwork + seed state + selection, in the 48 × 66 box
/// (Figma `Meadow/Markers`). Layers, bottom up: chassis, artwork, decoration
/// (or the curator glyph), then badges. The map coordinate is the terminal centre.
struct MarkerView<Artwork: View>: View {
    /// By ID, so SwiftUI compares a string per update rather than the whole definition.
    var skin: MarkerSkin
    var shape: MarkerShape
    var state: MarkerState
    var isSelected: Bool
    /// A Meadow-curated seed: the curator glyph sits on the ring at 200°,
    /// in place of the skin's decoration.
    var isCurated = false
    /// A cluster's seed count: drawn in slot A in place of the state badges.
    var count: Int?
    var countScale: CGFloat = 1
    /// Bump to play the skin's animation once without selecting (the picker's preview).
    var replay = 0
    @ViewBuilder var artwork: () -> Artwork

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// The stage turn this marker holds while its animation plays; nil at rest,
    /// so a marker at rest carries no animation views.
    @State private var turn: Int?
    private let stage = MarkerMotionStage.shared

    var body: some View {
        let look = skin.definition
        let playing = playing(look)
        ZStack {
            marker(look, playing: playing)
                // Reduce Motion: a 0.15 s cross-fade between sizes, no growth.
                .id(reduceMotion ? isSelected : false)
                .transition(.opacity)
        }
        .animation(selectionAnimation, value: isSelected)
        .overlay(alignment: .topLeading) {
            switch playing {
            case .petals: PetalBurst()
            case .sparkle: SparkleBurst()
            default: EmptyView()
            }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height)
        .contentShape(Rectangle())
        .onChange(of: isSelected) { _, selected in
            if selected { play() } else { turn = nil }
        }
        .onChange(of: replay) { play() }
        .task(id: turn) {
            // Selected: loops until deselected. A picker replay plays one cycle.
            guard turn != nil, !isSelected, let animation = skin.definition.animation else { return }
            // Cancelled with the view, so a marker scrolled away stops at once.
            try? await Task.sleep(for: .seconds(MarkerMotion.duration(of: animation)))
            turn = nil
        }
    }

    /// Starts the loop on select; a re-tap while playing does not restart it.
    private func play() {
        let look = skin.definition
        guard playing(look) == nil, look.animation != nil,
              MarkerMotion.mayPlay(reduceMotion: reduceMotion, scenePhase: scenePhase) else { return }
        turn = stage.begin()
    }

    /// The animation playing now, if this marker still holds the stage.
    private func playing(_ look: MarkerSkinDefinition) -> MarkerAnimation? {
        guard let turn, turn == stage.current else { return nil }
        return look.animation
    }

    private var selectionAnimation: Animation {
        if reduceMotion { return .easeInOut(duration: 0.15) }
        return isSelected ? MarkerMotion.select : MarkerMotion.deselect
    }

    private var scale: CGFloat { isSelected ? MarkerGeometry.selectedScale : 1 }

    private func marker(_ look: MarkerSkinDefinition, playing: MarkerAnimation?) -> some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                MarkerChassisView(skin: look, shape: shape)
                MarkerArtworkFrame(shape: shape, rect: look.artworkRect(shape),
                                   spins: playing == .record && shape == .circle) { artwork() }
                decoration(look, playing: playing)
            }
            .opacity(state.bodyOpacity)
            // Collected: 1 → 0.5 once the pluck is up (150–500 ms); Reduce Motion cross-fades in 200 ms.
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.35).delay(0.15),
                       value: state.isCollected)
            // Two fixed slots. Badges ride the scaled body but stay 16 pt, and stay opaque.
            let badges = state.badges
            if let count {
                MarkerCountBadge(count: count).scaleEffect(countScale / scale).position(MarkerGeometry.badgeSlots[0])
            } else if let first = badges.first {
                MarkerBadgeView(badge: first).scaleEffect(1 / scale).position(MarkerGeometry.badgeSlots[0])
            }
            if count == nil, badges.count > 1 {
                MarkerBadgeView(badge: badges[1]).scaleEffect(1 / scale).position(MarkerGeometry.badgeSlots[1])
            }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height, alignment: .topLeading)
        .scaleEffect(scale, anchor: MarkerGeometry.anchorUnit)
    }

    /// The skin's decoration, with the curator glyph drawn over it.
    @ViewBuilder private func decoration(_ look: MarkerSkinDefinition, playing: MarkerAnimation?) -> some View {
        skinDecoration(look, playing: playing)
        if isCurated {
            CuratorBadge(size: MarkerGeometry.curatorMarkSize, fill: .white, glyph: .black)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
                .position(MarkerGeometry.curatorMarkCentre)
        }
    }

    @ViewBuilder private func skinDecoration(_ look: MarkerSkinDefinition, playing: MarkerAnimation?) -> some View {
        if let name = look.decoration {
            // The exported slot reaches past the box to the left and top; its
            // bottom right corner is the box's.
            let image = Image(name + (shape == .circle ? "Circle" : "Square"))
                .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height,
                       alignment: .bottomTrailing)
                .accessibilityHidden(true)
            switch playing {
            case .rustle: image.modifier(CanopyRustle())
            case .record where shape == .square: image.modifier(DiscSlide())
            default: image
            }
        }
    }
}

/// Eldertree: the canopy sways about the body centre, on a loop.
private struct CanopyRustle: ViewModifier {

    func body(content: Content) -> some View {
        let centre = UnitPoint(x: MarkerGeometry.bodyCentre.x / MarkerGeometry.size.width,
                               y: MarkerGeometry.bodyCentre.y / MarkerGeometry.size.height)
        content.keyframeAnimator(initialValue: 0.0, repeating: true) { view, angle in
            view.rotationEffect(.degrees(angle), anchor: centre)
        } keyframes: { _ in
            for step in MarkerMotion.rustle {
                CubicKeyframe(step.angle, duration: step.duration)
            }
        }
    }
}

/// Vinyl sleeve: more of the disc edge comes out on the left, then goes back.
/// The edge grows from where it meets the sleeve, so it never leaves a gap.
private struct DiscSlide: ViewModifier {

    func body(content: Content) -> some View {
        let anchor = UnitPoint(x: MarkerMotion.discEdgeRight / MarkerGeometry.size.width, y: 0.5)
        let out = (MarkerMotion.discEdgeWidth + MarkerMotion.discTravel) / MarkerMotion.discEdgeWidth
        content.keyframeAnimator(initialValue: 1.0, repeating: true) { view, stretch in
            view.scaleEffect(x: stretch, y: 1, anchor: anchor)
        } keyframes: { _ in
            LinearKeyframe(out, duration: 0.45, timingCurve: MarkerMotion.fastOut)
            LinearKeyframe(1, duration: 0.45, timingCurve: .easeInOut)
            LinearKeyframe(1, duration: 0.3)
        }
    }
}

/// The artwork, clipped to the inset shape, with Figma's 0.5 pt dark rim and
/// soft top inner shadow.
struct MarkerArtworkFrame<Content: View>: View {
    var shape: MarkerShape
    var rect: CGRect
    /// Vinyl: the label turns like a playing record; the disc and its sheen stay put.
    var spins = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        let radius = shape == .circle ? rect.width / 2 : MarkerGeometry.squareArtworkCorner
        let clip = RoundedRectangle(cornerRadius: radius, style: .continuous)
        label
            .clipShape(clip)
            .overlay { MarkerArtworkRimView(shape: shape) }
            .frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
    }

    @ViewBuilder private var label: some View {
        let art = content().frame(width: rect.width, height: rect.height)
        if spins {
            art.modifier(LabelSpin())
        } else {
            art
        }
    }
}

/// Vinyl's label: one full turn, so it always settles upright. Built only
/// while it plays, so each play starts from upright.
private struct LabelSpin: ViewModifier {

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, repeating: true) { view, angle in
            view.rotationEffect(.degrees(angle))
        } keyframes: { _ in
            LinearKeyframe(360, duration: 1.2)
        }
    }
}

/// The rim and inner shadow over the artwork, as Figma draws it. Static, so
/// it is drawn once per shape into `MarkerChassisCache` rather than blurred live
/// on every marker.
struct MarkerArtworkRim: View {
    var shape: MarkerShape

    var body: some View {
        let rect = MarkerGeometry.artworkRect(shape)
        let radius = shape == .circle ? rect.width / 2 : MarkerGeometry.squareArtworkCorner
        let clip = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            clip.stroke(Color.black.opacity(0.35), lineWidth: 3)
                .blur(radius: 1.5)
                .offset(y: 0.5)
                .clipShape(clip)
            clip.strokeBorder(Color.black.opacity(0.22), lineWidth: 0.5)
        }
        .frame(width: rect.width, height: rect.height)
    }
}

private struct MarkerArtworkRimView: View {
    var shape: MarkerShape
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if let image = MarkerChassisCache.rim(for: shape, scale: displayScale) {
            Image(uiImage: image).resizable()
        }
    }
}

/// A cluster's count, built like a badge: 16 pt tall, white cut-out, contact shadow.
struct MarkerCountBadge: View {
    var count: Int

    var body: some View {
        Text(verbatim: count > 99 ? "99+" : "\(count)")
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .frame(minWidth: 14, minHeight: 14)
            .background(Color.accentColor.gradient, in: Capsule())
            .padding(1)
            .background(.white, in: Capsule())
            .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
            .dynamicTypeSize(.large)
    }
}

/// A state badge: Figma's vector, Ø16 disc with its 1 pt cut-out and shadow.
struct MarkerBadgeView: View {
    var badge: MarkerBadge

    var body: some View {
        // The exported page is 21 pt: the disc plus its shadow, centred 0.75 pt high.
        Image(badge.assetName)
            .frame(width: 21, height: 21)
            .offset(y: 0.75)
            .frame(width: MarkerGeometry.badgeSize, height: MarkerGeometry.badgeSize)
            .accessibilityHidden(true)
    }
}
