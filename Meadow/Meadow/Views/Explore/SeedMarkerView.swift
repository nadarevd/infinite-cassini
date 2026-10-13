import SwiftUI

/// A seed on the map: the planter's skin and shape around the seed's
/// artwork, with the viewer's state as badges (Figma `Meadow/Markers`).
/// Anchor its annotation at `MarkerGeometry.anchorUnit`.
struct SeedMarkerView: View {
    var seed: Seed
    /// A mystery says a seed is here and nothing about what it is: the soil
    /// face, and of the badges only Expiring (07b). The model has no artwork
    /// to leak by then anyway; this keeps the look right even when it does.
    var visibility: SeedVisibility = .revealed
    var isSelected = false
    /// Who is looking, for the Owned badge.
    var viewer: UUID?
    /// A reveal mid-turn (`MarkerBeatFrame.face`).
    var turn: MarkerBeatFrame.FaceTurn?

    var body: some View {
        let isMystery = visibility == .mystery
        let full = MarkerState(seed: seed, viewer: viewer)
        let state = isMystery ? MarkerState(isExpiring: full.isExpiring) : full
        MarkerView(skin: seed.planterMarkerSkin,
                   shape: seed.planterMarkerShape,
                   state: state,
                   // No curator glyph on the map: it crowds the skin and the
                   // badges. Curation shows in the seed's detail and to VoiceOver.
                   isSelected: isSelected) {
            SeedMarkerFace(seed: seed, isMystery: isMystery, turn: turn)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(state, isMystery: isMystery))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func accessibilityText(_ state: MarkerState, isMystery: Bool) -> String {
        let what = isMystery ? "Something's planted here. Get closer to see what." : seed.track.title
        let badges = state.badges.map(\.accessibilityText)
        let curated = seed.planterIsCurator && !isMystery ? ["Curated by Meadow."] : []
        let collected = seed.isCollectedByMe ? ["Collected."] : []
        return ([what] + collected + badges + curated).joined(separator: " ")
    }
}

/// What sits inside a seed's marker: its artwork, or the soil face while it
/// is a mystery. Mid-reveal both draw, the soil face turning away over the
/// artwork turning in (07d). The marker's artwork frame sizes and clips it.
struct SeedMarkerFace: View {
    var seed: Seed
    var isMystery: Bool
    var turn: MarkerBeatFrame.FaceTurn?

    var body: some View {
        if isMystery {
            MysteryFace()
        } else {
            // One structure with or without a turn, so the artwork keeps its
            // decoded image when the beat ends rather than reloading it.
            ZStack {
                artwork.scaleEffect(x: turn?.artworkScaleX ?? 1, y: 1)
                if let turn, turn.mysteryOpacity > 0, turn.mysteryScaleX > 0 {
                    MysteryFace()
                        .scaleEffect(x: turn.mysteryScaleX, y: 1)
                        .opacity(turn.mysteryOpacity)
                }
            }
        }
    }

    private var artwork: some View {
        ArtworkView(url: seed.track.artworkURL, size: MarkerGeometry.artworkRect(seed.planterMarkerShape).width,
                    cornerRadius: 0)
    }
}

/// Figma `Map/Mystery Face`: the soil the seed sits in, a few specks, and a
/// "?" whose dot is a seed. Vector, so nothing loads; no glow, no blur.
struct MysteryFace: View {
    private static let hook = SVGPath.path(
        "M14.5 15C14.5 11.6 17 9.2 20.2 9.2C23.4 9.2 25.8 11.5 25.8 14.5C25.8 17.2 24 18.5 22.3 19.7"
        + "C20.9 20.7 20.2 21.8 20.2 23.5V24.6")
    private static let dot = SVGPath.path(
        "M20.2 27.6C21.9 29.1 22.5 30.2 22.5 31.2C22.5 32.5 21.5 33.5 20.2 33.5C18.9 33.5 17.9 32.5 17.9 31.2"
        + "C17.9 30.2 18.5 29.1 20.2 27.6Z")
    private static let specks = [(9.1, 27.1, 1.1), (29.8, 9.8, 0.8), (31.7, 29.2, 1.2), (11.7, 11.7, 0.7)]
        .map { x, y, radius in CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2) }

    var body: some View {
        Canvas { context, size in
            let palette = IllustrationPalette.self
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.soil))
            // Drawn on the design's 40 pt face, scaled to the slot.
            context.scaleBy(x: size.width / 40, y: size.height / 40)
            for speck in Self.specks {
                context.fill(Path(ellipseIn: speck), with: .color(palette.soilHighlight))
            }
            context.stroke(Self.hook, with: .color(palette.mysteryGlyph),
                           style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
            context.fill(Self.dot, with: .color(palette.mysteryGlyph))
        }
        .accessibilityHidden(true)
    }
}
