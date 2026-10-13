import CoreLocation

/// The map's three bands (Figma `Meadow/Map Engagement` · 07): beyond
/// `GameRules.discoveryRadius` only the rustle says seeds are there; inside
/// it every seed sits at its real spot as a mystery marker; inside
/// `GameRules.revealRadius` it reveals, and stays revealed for good.
///
/// Which seeds the map draws, and which are due a reveal, are decided here
/// as plain values, so `AppModel` only applies them and the map only draws.
enum MysteryFunnel {
    /// A mystery appears at the discovery radius but only goes back to the
    /// rustle past this, so walking along the edge does not flicker.
    static let hideRadius: CLLocationDistance = 550

    /// The mysteries the map hides from `here`: past `hideRadius`, or between
    /// the two edges if they were hidden already. Revealed seeds are never
    /// hidden: they are drawn as themselves at any distance. Without a fix
    /// nothing is hidden, since nothing can be measured.
    static func hidden(_ seeds: [Seed], at here: CLLocationCoordinate2D?, viewer: UUID,
                       previously: Set<UUID>) -> Set<UUID> {
        guard let here else { return [] }
        return Set(seeds.lazy.filter { seed in
            guard seed.visibility(viewer: viewer) == .mystery else { return false }
            let metres = seed.distance(from: here)
            if metres > hideRadius { return true }
            return metres > GameRules.discoveryRadius && previously.contains(seed.id)
        }.map(\.id))
    }

    /// The mysteries inside the reveal ring, nearest first: the ones to ask
    /// `reveal_seed` about, skipping those already being asked.
    static func due(_ seeds: [Seed], at here: CLLocationCoordinate2D, viewer: UUID,
                    skipping asked: Set<UUID> = []) -> [Seed] {
        seeds
            .filter { $0.visibility(viewer: viewer) == .mystery && !asked.contains($0.id) }
            .map { ($0, $0.distance(from: here)) }
            .filter { $0.1 <= GameRules.revealRadius }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
    }

    /// The fetched seeds flagged revealed wherever `visibility` already says
    /// so (your own, collected) or this device remembers a reveal a server
    /// without 036 forgot. Only a copy that carries its song can be revealed;
    /// a withheld one stays a mystery.
    static func remembering(_ seeds: [Seed], revealed: Set<UUID>, viewer: UUID) -> [Seed] {
        seeds.map { seed in
            guard !seed.isRevealedToMe, !seed.isTrackWithheld,
                  revealed.contains(seed.id) || seed.visibility(viewer: viewer) == .revealed else { return seed }
            var copy = seed
            copy.isRevealedToMe = true
            return copy
        }
    }
}
