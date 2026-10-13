import CoreLocation

extension AppModel {
    /// What the map's seed compass shows. See `SeedCompass.state`.
    var seedCompass: SeedCompass.State {
        let denied = location.authorizationStatus == .denied || location.authorizationStatus == .restricted
        guard let here = location.currentCoordinate, !denied else { return .locationOff }
        let viewer = backend.currentUserID
        let reaches = nearbySeeds.map { (seed: $0, reach: $0.reach(from: here, viewer: viewer)) }
        let collectable = reaches.first { $0.reach.isCollectable }?.seed
        let onMap = reaches
            .compactMap { pair in pair.reach.distance.map { (seed: pair.seed, metres: $0) } }
            .min { $0.metres < $1.metres }
            .map { NearestSeed.coarsened(metres: $0.metres,
                                         azimuth: CompassPoint.azimuth(from: here, to: $0.seed.coordinate)) }
        return SeedCompass.state(hasLocation: true, collectable: collectable, nearestOnMap: onMap, hint: nearestSeed)
    }

    /// The area to rustle: only for the server's answer, and only while the
    /// compass is pointing at it.
    var rustleArea: SeedArea? {
        guard case .pointing(let nearest) = seedCompass else { return nil }
        return nearest.area
    }

    /// Every area to rustle: with the experiment on, each `seed_areas` cell
    /// (plus the nearest seed's); off, or without 034, the nearest alone.
    var rustleAreas: [SeedArea] {
        guard settings.multiRustle else { return rustleArea.map { [$0] } ?? [] }
        return RustlePatches.areas(fetched: seedAreas, nearest: rustleArea)
    }
}
