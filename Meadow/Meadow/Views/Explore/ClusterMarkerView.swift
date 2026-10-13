import SwiftUI

/// Several seeds sharing a spot (`Meadow/Map Engagement` · 07c): its
/// representative's marker (a revealed seed if any, else the newest) with the
/// total in badge slot A, and no other badges: the count is the one thing a
/// cluster has to say.
struct ClusterMarkerView: View {
    var cluster: SeedCluster
    /// Whether the representative is still a mystery: then it shows the soil face.
    var isMystery = false
    var isSelected = false
    /// The count bubble's pulse when a plant lands or a seed reveals inside the cluster.
    var countScale: CGFloat = 1
    /// The face turning over, when the representative itself reveals.
    var turn: MarkerBeatFrame.FaceTurn?

    private var seed: Seed { cluster.representative }

    var body: some View {
        MarkerView(skin: seed.planterMarkerSkin,
                   shape: seed.planterMarkerShape,
                   state: MarkerState(isCollected: cluster.seeds.allSatisfy(\.isCollectedByMe)),
                   isSelected: isSelected,
                   count: cluster.seeds.count, countScale: countScale) {
            SeedMarkerFace(seed: seed, isMystery: isMystery, turn: turn)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(cluster.seeds.count) seeds planted here")
        .accessibilityAddTraits(.isButton)
    }
}
