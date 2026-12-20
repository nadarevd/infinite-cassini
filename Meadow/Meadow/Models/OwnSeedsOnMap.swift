import Foundation
import CoreLocation
import MapKit

/// Your own seeds on the map wherever they are (owner, 1.2.4).
///
/// The nearby fetch answers for 500 m around you, so a seed you planted
/// across town was missing when you panned there. Your planted list
/// (`garden_planted`) already has every one of your seeds with its exact
/// spot and song, so the live ones the nearby fetch did not return are added
/// to the map, drawn only. Everything that acts on distance (reveal,
/// collect, the compass, bands, genres) keeps reading the nearby seeds alone.
enum OwnSeedsOnMap {

    /// Your live seeds the nearby fetch did not return, in your current
    /// marker (the planted list carries no skin; see sql/003). Nearby copies
    /// win: they carry the server's live counts and decoration.
    static func far(own: [Seed], nearby: [Seed], viewer: UUID?, now: Date,
                    skin: MarkerSkin?, shape: MarkerShape?) -> [Seed] {
        guard let viewer else { return [] }
        let nearbyIDs = Set(nearby.map(\.id))
        var seen = Set<UUID>()
        return own.compactMap { seed in
            guard seed.planterID == viewer, !seed.isExpired(at: now),
                  !nearbyIDs.contains(seed.id), seen.insert(seed.id).inserted else { return nil }
            var drawn = seed
            if let skin { drawn.planterMarkerSkin = skin }
            if let shape { drawn.planterMarkerShape = shape }
            return drawn
        }
    }

    /// The seeds worth clustering for the camera at rest in `region`: all
    /// near you, and the rest only on or around the screen. Clustering
    /// compares seeds pairwise, so a few hundred far seeds off screen would
    /// cost every redraw for nothing. With no settled region yet, all.
    static func drawable(_ seeds: [Seed], user: CLLocationCoordinate2D?,
                         region: MKCoordinateRegion?) -> [Seed] {
        guard let region else { return seeds }
        // A screen's width or height of margin on every side, so a short pan
        // finds markers already there.
        let latHalf = region.span.latitudeDelta * 1.5, lonHalf = region.span.longitudeDelta * 1.5
        let near = user.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
        return seeds.filter { seed in
            if abs(seed.latitude - region.center.latitude) <= latHalf,
               abs(seed.longitude - region.center.longitude) <= lonHalf { return true }
            guard let near else { return false }
            return near.distance(from: CLLocation(latitude: seed.latitude, longitude: seed.longitude))
                <= GameRules.discoveryRadius + GameRules.refetchDistance
        }
    }
}
