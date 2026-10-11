import SwiftUI

/// One marker: skin + artwork + seed state + selection, in the 48 × 66 box
/// (Figma `Meadow/Markers`). Layers, bottom up: chassis, artwork, decoration
/// or edition mark, then badges. The map coordinate is the terminal centre.
struct MarkerView<Artwork: View>: View {
    /// By ID, so SwiftUI compares a string per update rather than the whole definition.
    var skin: MarkerSkin
    var shape: MarkerShape
    var state: MarkerState
    var isSelected: Bool
    /// A Meadow-curated seed: the curator glyph takes the edition-mark spot
    /// when the skin has no mark of its own.
    var isCurated = false
    /// A cluster's seed count: drawn in slot A in place of the state badges.
    var count: Int?
    @ViewBuilder var artwork: () -> Artwork

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// Bumped once per select that may play the skin's animation.
    @State private var plays = 0
    /// True only while the petals fall, so a marker at rest carries no animation views.
    @State private var petalsFalling = false
    @State private var spin: Double = 0

    var body: some View {
        ZStack {
            marker
                // Reduce Motion: a 0.15 s cross-fade between sizes, no growth.
                .id(reduceMotion ? isSelected : false)
                .transition(.opacity)
        }
        .animation(selectionAnimation, value: isSelected)
        .overlay(alignment: .topLeading) {
            if petalsFalling { PetalBurst() }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height)
        .contentShape(Rectangle())
        .onChange(of: isSelected) { _, selected in
            guard selected, MarkerMotion.mayPlay(reduceMotion: reduceMotion, scenePhase: scenePhase) else { return }
            plays += 1
            if look.animation == .spin {
                // A full turn, so the artwork always settles upright.
                withAnimation(MarkerMotion.spin) { spin += 360 }
            }
        }
        .task(id: plays) {
            guard plays > 0, look.animation == .petals else { return }
            petalsFalling = true
            // Cancelled with the view, so a marker scrolled away stops at once.
            try? await Task.sleep(for: .seconds(MarkerMotion.petalsDuration))
            petalsFalling = false
        }
    }

    private var look: MarkerSkinDefinition { skin.definition }

    private var selectionAnimation: Animation {
        if reduceMotion { return .easeInOut(duration: 0.15) }
        return isSelected ? MarkerMotion.select : MarkerMotion.deselect
    }

    private var scale: CGFloat { isSelected ? MarkerGeometry.selectedScale : 1 }

    private var marker: some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                MarkerChassisView(skin: look, shape: shape)
                MarkerArtworkFrame(shape: shape, rotation: spin) { artwork() }
                decoration
            }
            .opacity(state.bodyOpacity)
            // Two fixed slots. Badges ride the scaled body but stay 16 pt, and stay opaque.
            let badges = state.badges
            if let count {
                MarkerCountBadge(count: count).scaleEffect(1 / scale).position(MarkerGeometry.badgeSlots[0])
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

    /// An edition replaces the skin's decorations; both stay in the left half.
    @ViewBuilder private var decoration: some View {
        if let mark = look.editionMark {
            EditionMarkView(mark: mark).position(MarkerGeometry.editionMarkCentre)
        } else if isCurated {
            CuratorBadge(size: MarkerGeometry.editionMarkSize, fill: .white, glyph: .black)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
                .position(MarkerGeometry.editionMarkCentre)
        } else if let name = look.decoration {
            // The exported slot is wider than 48 pt to the left; its right edge is the box's.
            Image(name + (shape == .circle ? "Circle" : "Square"))
                .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height,
                       alignment: .topTrailing)
                .accessibilityHidden(true)
        }
    }
}

/// The artwork, clipped to the inset shape, with Figma's 0.5 pt dark rim and
/// soft top inner shadow.
struct MarkerArtworkFrame<Content: View>: View {
    var shape: MarkerShape
    /// Degrees; the vinyl edition turns the artwork, never the chassis.
    var rotation: Double = 0
    @ViewBuilder var content: () -> Content

    var body: some View {
        let rect = MarkerGeometry.artworkRect(shape)
        let radius = shape == .circle ? rect.width / 2 : MarkerGeometry.squareArtworkCorner
        let clip = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content()
            .frame(width: rect.width, height: rect.height)
            .rotationEffect(.degrees(rotation))
            .clipShape(clip)
            .overlay { MarkerArtworkRimView(shape: shape) }
            .offset(x: rect.minX, y: rect.minY)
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

/// Ø12 disc in the edition's colour with a 1.5 pt white cut-out.
struct EditionMarkView: View {
    var mark: MarkerSkinDefinition.EditionMark

    var body: some View {
        Circle()
            .fill(Color(markerHex: mark.fill))
            .overlay {
                Text(verbatim: mark.text)
                    .font(.system(size: 7, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: MarkerGeometry.editionMarkSize, height: MarkerGeometry.editionMarkSize)
            .padding(1.5)
            .background(.white, in: Circle())
            .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
            .accessibilityHidden(true)
    }
}
