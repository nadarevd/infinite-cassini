import SwiftUI

/// Several seeds sharing a spot. The Figma page has no cluster frame, so this
/// is the newest seed's own marker with a count in badge slot A, and no other
/// badges: the count is the one thing a cluster has to say.
struct ClusterMarkerView: View {
    var cluster: SeedCluster
    /// Which seeds in the cluster are still a mystery from here. A mystery
    /// representative shows a `MysterySeedDisc` rather than its artwork.
    var isMystery: (Seed) -> Bool = { _ in false }
    var isSelected = false

    private var seed: Seed { cluster.representative }

    var body: some View {
        let side = MarkerGeometry.artworkRect(seed.planterMarkerShape).width
        MarkerView(skin: seed.planterMarkerSkin.definition,
                   shape: seed.planterMarkerShape,
                   state: MarkerState(isCollected: cluster.seeds.allSatisfy(\.isCollectedByMe)),
                   isSelected: isSelected,
                   isCurated: seed.planterIsCurator) {
            if isMystery(seed) {
                MysterySeedDisc(size: side, tint: .accentColor)
            } else {
                ArtworkView(url: seed.track.artworkURL, size: side, cornerRadius: 0)
            }
        }
        .overlay(alignment: .topLeading) {
            ClusterCount(count: cluster.seeds.count)
                .position(MarkerGeometry.badgeSlots[0])
                .scaleEffect(isSelected ? MarkerGeometry.selectedScale : 1, anchor: MarkerGeometry.anchorUnit)
                .animation(isSelected ? MarkerMotion.select : MarkerMotion.deselect, value: isSelected)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(cluster.seeds.count) seeds planted here")
        .accessibilityAddTraits(.isButton)
    }
}

/// The count, built like a badge: 16 pt tall, white cut-out, contact shadow.
private struct ClusterCount: View {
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
