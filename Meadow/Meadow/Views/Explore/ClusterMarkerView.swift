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
    /// The count bubble's pulse when a plant lands inside the cluster.
    var countScale: CGFloat = 1

    private var seed: Seed { cluster.representative }

    var body: some View {
        MarkerView(skin: seed.planterMarkerSkin,
                   shape: seed.planterMarkerShape,
                   state: MarkerState(isCollected: cluster.seeds.allSatisfy(\.isCollectedByMe)),
                   isSelected: isSelected,
                   count: cluster.seeds.count, countScale: countScale) {
            SeedMarkerFace(seed: seed, isMystery: isMystery(seed))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(cluster.seeds.count) seeds planted here")
        .accessibilityAddTraits(.isButton)
    }
}
