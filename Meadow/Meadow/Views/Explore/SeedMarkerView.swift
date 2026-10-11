import SwiftUI

/// A seed on the map: the planter's skin and shape around the seed's
/// artwork, with the viewer's state as badges (Figma `Meadow/Markers`).
/// Anchor its annotation at `MarkerGeometry.anchorUnit`.
struct SeedMarkerView: View {
    var seed: Seed
    /// Beyond `GameRules.revealRadius` the marker says a seed is here and
    /// nothing about what it is. The model usually has no artwork to leak by
    /// then anyway; this keeps the look right even when it does.
    var visibility: SeedVisibility = .revealed
    var isSelected = false
    /// Who is looking, for the Owned badge.
    var viewer: UUID?

    var body: some View {
        let state = MarkerState(seed: seed, viewer: viewer)
        MarkerView(skin: seed.planterMarkerSkin,
                   shape: seed.planterMarkerShape,
                   state: state,
                   isSelected: isSelected,
                   // Meadow's own seed, even as a mystery: who planted it was
                   // never the secret, and a curated pick must not pass for a
                   // stranger's.
                   isCurated: seed.planterIsCurator) {
            SeedMarkerFace(seed: seed, isMystery: visibility == .mystery)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(state))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func accessibilityText(_ state: MarkerState) -> String {
        let what = visibility == .mystery ? "Something's planted here. Get closer to see what." : seed.track.title
        let badges = state.badges.map(\.accessibilityText)
        let curated = seed.planterIsCurator ? ["Curated by Meadow."] : []
        let collected = seed.isCollectedByMe ? ["Collected."] : []
        return ([what] + collected + badges + curated).joined(separator: " ")
    }
}

/// What sits inside a seed's marker: its artwork, or the mystery disc when
/// it is too far away to show, sized to the planter's shape.
struct SeedMarkerFace: View {
    var seed: Seed
    var isMystery: Bool

    var body: some View {
        let side = MarkerGeometry.artworkRect(seed.planterMarkerShape).width
        if isMystery {
            MysterySeedDisc(size: side, tint: .accentColor)
        } else {
            ArtworkView(url: seed.track.artworkURL, size: side, cornerRadius: 0)
        }
    }
}

/// The face of a seed you are not close enough to see: a frosted, tinted disc
/// with a question mark. No artwork is loaded behind it, so nothing can show
/// through the blur.
struct MysterySeedDisc: View {
    var size: CGFloat
    var tint: Color

    var body: some View {
        Rectangle()
            .fill(tint.gradient.opacity(0.55))
            .background(.ultraThinMaterial)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "questionmark")
                    .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 1)
            }
    }
}
