import CoreLocation

extension AppModel {
    /// What the map's seed compass shows. See `SeedCompass.state`.
    var seedCompass: SeedCompass.State {
        let denied = location.authorizationStatus == .denied || location.authorizationStatus == .restricted
        guard let here = location.currentCoordinate, !denied else { return .locationOff }
        let onMap = SeedCompass.onMap(nearbySeeds, from: here, viewer: backend.currentUserID)
        return SeedCompass.state(hasLocation: true, collectable: onMap.collectable, nearestOnMap: onMap.nearest, hint: nearestSeed)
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
