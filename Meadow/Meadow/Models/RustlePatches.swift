import CoreLocation
import MapKit

/// The multi-area rustle experiment (owner, 0.3.0): a patch of tufts over
/// every ~150 m cell with seeds outside your discovery radius (`seed_areas`),
/// not only over the nearest one. Which areas to fetch, draw and animate is
/// decided here, as plain values, so the map view only draws.
///
/// Behind `Settings.multiRustle` so the owner can compare it with the single
/// patch over `nearest_seed`'s area.
enum RustlePatches {
    /// What `seed_areas` is asked for around you, in metres.
    static let fetchRadius: CLLocationDistance = 2_000
    /// `seed_areas` allows 20 calls an hour (MW429). The app asks at most
    /// every three minutes, sooner only after walking this far, and only
    /// when a nearby fetch runs (itself only after moving), so standing
    /// still asks nothing.
    static let minimumInterval: TimeInterval = 180
    static let jumpDistance: CLLocationDistance = 500
    /// Patches gusting at once. The rest of those on screen stay still, so a
    /// busy neighbourhood costs at most this many paused-or-running timelines.
    static let maxAnimating = 8
    /// Two patches closer than this on screen merge into one: at a far zoom
    /// 150 m cells would draw sprigs on top of each other.
    static let minSeparationPoints: Double = 36

    static func shouldAsk(last: (at: Date, from: CLLocationCoordinate2D)?, here: CLLocationCoordinate2D,
                          now: Date = .now) -> Bool {
        guard let last else { return true }
        let moved = CLLocation(latitude: last.from.latitude, longitude: last.from.longitude)
            .distance(from: CLLocation(latitude: here.latitude, longitude: here.longitude))
        return moved > jumpDistance || now.timeIntervalSince(last.at) >= minimumInterval
    }

    /// The areas to draw: the server's list when it answered, plus the
    /// nearest seed's area if the list missed it (it only looks 2 km out).
    /// Nil `fetched` means `seed_areas` is missing or failed: then it is the
    /// single nearest area, exactly as before the experiment.
    static func areas(fetched: [SeedArea]?, nearest: SeedArea?) -> [SeedArea] {
        guard let fetched else { return nearest.map { [$0] } ?? [] }
        guard let nearest, !fetched.contains(nearest) else { return fetched }
        return [nearest] + fetched
    }

    /// One patch on the map: the area, whether it may gust, and whether it
    /// is the nearest (the one the compass tap rustles).
    struct Patch: Identifiable, Equatable {
        var area: SeedArea
        var animates: Bool
        var isNearest: Bool
        var id: String { "\(area.center.latitude),\(area.center.longitude)" }
    }

    /// The patches to mount for the settled camera `region`: only areas on
    /// screen (with a margin, so a short pan does not pop them), thinned so
    /// none overlap at this zoom, and only the first `maxAnimating` (nearest
    /// first, the server's order) allowed to gust.
    static func patches(_ areas: [SeedArea], nearest: SeedArea?, region: MKCoordinateRegion?,
                        metersPerPoint: Double) -> [Patch] {
        let onScreen = areas.filter { area in region.map { contains($0, area.center) } ?? true }
        var kept: [SeedArea] = []
        let separation = minSeparationPoints * metersPerPoint
        for area in onScreen where !kept.contains(where: { distance($0.center, area.center) < separation }) {
            kept.append(area)
        }
        return kept.enumerated().map { index, area in
            Patch(area: area, animates: index < maxAnimating, isNearest: area == nearest)
        }
    }

    /// Whether `point` is inside `region`, grown by a quarter on each side.
    static func contains(_ region: MKCoordinateRegion, _ point: CLLocationCoordinate2D) -> Bool {
        let halfLat = region.span.latitudeDelta * 0.75
        let halfLng = region.span.longitudeDelta * 0.75
        var deltaLng = abs(point.longitude - region.center.longitude)
        if deltaLng > 180 { deltaLng = 360 - deltaLng }
        return abs(point.latitude - region.center.latitude) <= halfLat && deltaLng <= halfLng
    }

    private static func distance(_ lhs: CLLocationCoordinate2D, _ rhs: CLLocationCoordinate2D) -> CLLocationDistance {
        CLLocation(latitude: lhs.latitude, longitude: lhs.longitude)
            .distance(from: CLLocation(latitude: rhs.latitude, longitude: rhs.longitude))
    }

    /// `seed_areas` (034) for the demo world, from the same grid as
    /// `meadow_area_cell`: one cell per area with collectable seeds within
    /// `radius`, minus cells whose seeds are all inside the discovery
    /// radius (those are on the map already), nearest first, at most 40.
    static func cells(of seeds: [CLLocationCoordinate2D], around here: CLLocationCoordinate2D,
                      radius: CLLocationDistance) -> [SeedArea] {
        var byCell: [String: (area: SeedArea, outside: Bool)] = [:]
        for seed in seeds where distance(seed, here) <= radius {
            let area = SeedArea.cell(containing: seed)
            let key = "\(area.center.latitude),\(area.center.longitude)"
            let outside = distance(seed, here) > GameRules.discoveryRadius
            byCell[key] = (area, (byCell[key]?.outside ?? false) || outside)
        }
        return byCell.values.filter(\.outside).map(\.area)
            .sorted { distance($0.center, here) < distance($1.center, here) }
            .prefix(40).map { $0 }
    }
}

/// One `seed_areas` row, decoded defensively: the RPC is new, and a row
/// missing a field is skipped rather than failing the whole answer.
struct SeedAreaRow: Decodable {
    var area: SeedArea?

    private enum CodingKeys: String, CodingKey {
        case lat = "area_lat", lng = "area_lng", radius = "area_radius_m"
    }

    init(from decoder: Decoder) throws {
        guard let container = try? decoder.container(keyedBy: CodingKeys.self),
              let lat = try? container.decode(Double.self, forKey: .lat),
              let lng = try? container.decode(Double.self, forKey: .lng),
              let radius = try? container.decode(Double.self, forKey: .radius),
              (-90...90).contains(lat), (-180...180).contains(lng), radius > 0 else { return }
        area = SeedArea(center: CLLocationCoordinate2D(latitude: lat, longitude: lng), radiusMeters: radius)
    }
}
