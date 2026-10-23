import Foundation
import CoreLocation

/// A group of seeds that land close enough together on screen to overlap.
///
/// Two seeds planted metres apart become indistinguishable once you zoom out,
/// and whichever annotation happens to be on top swallows the tap. Merging them
/// into one marker removes the ambiguity instead of gambling on hit-testing.
struct SeedCluster: Identifiable, Hashable {
    var seeds: [Seed]
    var coordinate: CLLocationCoordinate2D

    /// Stable across recomputes: the smallest id in the group, so SwiftUI keeps
    /// annotation identity while the camera moves.
    var id: UUID { seeds.map(\.id).min() ?? UUID() }

    var isSingle: Bool { seeds.count == 1 }
    /// The seed whose face the cluster shows: one you can already see if
    /// there is one, otherwise the newest (Figma `Meadow/Map Engagement` · 07c).
    var representative: Seed { seeds.first(where: \.showsFace) ?? seeds[0] }

    /// Any seed in the group already collected shows the group as collected.
    var containsCollected: Bool { seeds.contains(where: \.isCollectedByMe) }

    static func == (lhs: SeedCluster, rhs: SeedCluster) -> Bool {
        lhs.id == rhs.id && lhs.seeds.count == rhs.seeds.count
    }

    /// Whether this marker shows the selected animation. A seed picked from a
    /// stack keeps its marker animated: the cluster while it still holds the
    /// seed, the seed's own marker once the map splits it out.
    func isSelected(openStackID: UUID?, mysterySeedID: UUID?, playerSeedID: UUID?) -> Bool {
        if id == openStackID { return true }
        for focused in [mysterySeedID, playerSeedID].compactMap({ $0 })
        where seeds.contains(where: { $0.id == focused }) { return true }
        return false
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(seeds.count)
    }
}

extension Seed {
    /// Its artwork can be drawn. Clustering does not know who is looking, so
    /// it reads the flag `MysteryFunnel.remembering` sets for your own seeds.
    var showsFace: Bool { !isTrackWithheld && isRevealedToMe }
}

enum SeedClustering {

    /// Groups seeds whose markers would overlap at the current zoom.
    ///
    /// `thresholdMeters` is the on-screen marker size converted into ground
    /// distance, so clusters dissolve naturally as you zoom in.
    static func cluster(_ seeds: [Seed], thresholdMeters: CLLocationDistance) -> [SeedCluster] {
        guard thresholdMeters > 0 else {
            return seeds.map { SeedCluster(seeds: [$0], coordinate: $0.coordinate) }
        }

        // Deterministic order in, deterministic clusters out — otherwise the
        // grouping reshuffles on every refetch.
        let ordered = seeds.sorted { $0.id.uuidString < $1.id.uuidString }
        var groups: [[Seed]] = []

        for seed in ordered {
            let location = CLLocation(latitude: seed.latitude, longitude: seed.longitude)
            var placed = false

            for index in groups.indices {
                let anchor = groups[index][0]
                let anchorLocation = CLLocation(latitude: anchor.latitude, longitude: anchor.longitude)
                if location.distance(from: anchorLocation) <= thresholdMeters {
                    groups[index].append(seed)
                    placed = true
                    break
                }
            }
            if !placed { groups.append([seed]) }
        }

        return groups.map { group in
            // Newest first, so the stack reads like a feed.
            let sorted = group.sorted { $0.createdAt > $1.createdAt }
            return SeedCluster(seeds: sorted, coordinate: centroid(of: sorted))
        }
    }

    private static func centroid(of seeds: [Seed]) -> CLLocationCoordinate2D {
        guard !seeds.isEmpty else { return CLLocationCoordinate2D() }
        let lat = seeds.reduce(0) { $0 + $1.latitude } / Double(seeds.count)
        let lng = seeds.reduce(0) { $0 + $1.longitude } / Double(seeds.count)
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
}
