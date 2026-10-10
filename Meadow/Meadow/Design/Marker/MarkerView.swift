import SwiftUI

/// One marker: skin + artwork + seed state + selection, in the 48 × 66 box
/// (Figma `Meadow/Markers`). Layers, bottom up: chassis, artwork, decoration
/// or edition mark, then badges. The map coordinate is the terminal centre.
struct MarkerView<Artwork: View>: View {
    var skin: MarkerSkinDefinition
    var shape: MarkerShape
    var state: MarkerState
    var isSelected: Bool
    /// A Meadow-curated seed: the curator glyph takes the edition-mark spot
    /// when the skin has no mark of its own.
    var isCurated = false
    @ViewBuilder var artwork: () -> Artwork

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// Bumped once per select that may play the skin's animation.
    @State private var plays = 0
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
            if skin.animation == .petals {
                PetalBurst(trigger: plays)
            }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height)
        .contentShape(Rectangle())
        .onChange(of: isSelected) { _, selected in
            guard selected, MarkerMotion.mayPlay(reduceMotion: reduceMotion, scenePhase: scenePhase) else { return }
            plays += 1
            if skin.animation == .spin {
                withAnimation(MarkerMotion.spin) { spin += 180 }
            }
        }
    }

    private var selectionAnimation: Animation {
        if reduceMotion { return .easeInOut(duration: 0.15) }
        return isSelected ? MarkerMotion.select : MarkerMotion.deselect
    }

    private var scale: CGFloat { isSelected ? MarkerGeometry.selectedScale : 1 }

    private var marker: some View {
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                MarkerChassisView(skin: skin, shape: shape)
                MarkerArtworkFrame(shape: shape, rotation: spin) { artwork() }
                decoration
            }
            .opacity(state.bodyOpacity)
            // Badges ride the scaled body but stay 16 pt, and stay opaque.
            ForEach(Array(state.badges.enumerated()), id: \.element) { index, badge in
                MarkerBadgeView(badge: badge)
                    .scaleEffect(1 / scale)
                    .position(MarkerGeometry.badgeSlots[index])
            }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height, alignment: .topLeading)
        .scaleEffect(scale, anchor: MarkerGeometry.anchorUnit)
    }

    /// An edition replaces the skin's decorations; both stay in the left half.
    @ViewBuilder private var decoration: some View {
        if let mark = skin.editionMark {
            EditionMarkView(mark: mark).position(MarkerGeometry.editionMarkCentre)
        } else if isCurated {
            CuratorBadge(size: MarkerGeometry.editionMarkSize, fill: .white, glyph: .black)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
                .position(MarkerGeometry.editionMarkCentre)
        } else if let name = skin.decoration {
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
            .overlay {
                clip.stroke(Color.black.opacity(0.35), lineWidth: 3)
                    .blur(radius: 1.5)
                    .offset(y: 0.5)
                    .clipShape(clip)
            }
            .overlay { clip.strokeBorder(Color.black.opacity(0.22), lineWidth: 0.5) }
            .offset(x: rect.minX, y: rect.minY)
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
