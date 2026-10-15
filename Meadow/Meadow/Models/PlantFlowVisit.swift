import Foundation

/// One opening of the plant flow, from the song search to the planted seed
/// or to closing it, for the activation funnel: opened, then succeeded or
/// abandoned, each saying whether it was the person's first seed.
struct PlantFlowVisit: Equatable {
    /// Where it was opened: `map` (the plant button) or `player`.
    var surface: String
    var isFirstPlant: Bool
    var planted = false

    var props: [String: Analytics.Value] {
        ["surface": .string(surface), "first": .bool(isFirstPlant)]
    }

    /// Whether a person has ever planted, from what the app holds: the
    /// profile's count (stale after a plant this launch) and the garden.
    static func isFirstPlant(profileCount: Int?, plantedInGarden: Int) -> Bool {
        (profileCount ?? 0) == 0 && plantedInGarden == 0
    }
}
