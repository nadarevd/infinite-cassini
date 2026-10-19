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
        #if DEBUG
        let areas = settings.multiRustle
            ? RustlePatches.areas(fetched: seedAreas, nearest: rustleArea)
            : rustleArea.map { [$0] } ?? []
        #else
        let areas = rustleArea.map { [$0] } ?? []
        #endif
        // Inside the discovery radius seeds are drawn as mysteries, so a
        // patch there (a stale answer from before the walk) would signal twice.
        guard backend.mapsMysteries, let here = location.currentCoordinate else { return areas }
        let mine = CLLocation(latitude: here.latitude, longitude: here.longitude)
        return areas.filter {
            mine.distance(from: CLLocation(latitude: $0.center.latitude, longitude: $0.center.longitude))
                > GameRules.discoveryRadius
        }
    }
}
