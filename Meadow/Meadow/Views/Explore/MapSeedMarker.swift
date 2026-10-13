import SwiftUI

/// One seed or a cluster on the Explore map, playing its lifecycle beat if it
/// has one (`MarkerBeats`), padded for the map's annotation.
struct MapSeedMarker: View {
    /// Passed in, not read from the environment: MapKit hosts annotation
    /// content on its own, and the test host crashed reading it there.
    var model: AppModel
    var cluster: SeedCluster
    var isSelected = false

    var body: some View {
        let beats = model.markerBeats.beats
        let beat = cluster.isSingle ? beats[cluster.id] : MarkerLifecycle.clusterBeat(cluster.seeds, beats: beats)
        let style = cluster.representative.planterMarkerSkin.definition.lifecycle ?? .sprout
        MarkerBeatPlayer(beat: beat, style: style) { countScale in
            if cluster.isSingle {
                SeedMarkerView(seed: cluster.representative,
                               visibility: model.visibility(of: cluster.representative),
                               isSelected: isSelected,
                               viewer: model.me?.id)
            } else {
                ClusterMarkerView(cluster: cluster, isMystery: { !model.visibility(of: $0).isRevealed },
                                  isSelected: isSelected, countScale: countScale)
            }
        }
        // Room for decorations past the box (Eldertree's canopy) and the soil
        // ring under the terminal, which the map would clip.
        .padding(MarkerGeometry.mapOverhang)
    }
}
