import Foundation
import CoreLocation

/// Where the closest seed is, roughly, for the map's seed compass: how far,
/// which way, and (033) the ~150 m area it is in, for the rustle.
///
/// Deliberately coarse. The server (`nearest_seed`, 021) rounds the distance
/// and gives one of eight compass points, so the answer helps somebody choose
/// a direction to walk and cannot be used to find a seed's spot. `MockBackend`
/// coarsens with the same rules through `coarsened(metres:azimuth:)`.
struct NearestSeed: Equatable, Decodable {
    var distanceMeters: Int
    var bearing: CompassPoint
    /// Nil from a server without 033, and when the seed is already within
    /// the collect radius: then the compass shows and nothing rustles.
    var area: SeedArea?

    enum CodingKeys: String, CodingKey {
        case distanceMeters = "distance_m"
        case bearing
        case areaLat = "area_lat", areaLng = "area_lng", areaRadius = "area_radius_m"
    }

    init(distanceMeters: Int, bearing: CompassPoint, area: SeedArea? = nil) {
        self.distanceMeters = distanceMeters
        self.bearing = bearing
        self.area = area
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        distanceMeters = try container.decode(Int.self, forKey: .distanceMeters)
        bearing = try container.decode(CompassPoint.self, forKey: .bearing)
        // All three or none: half an area is no area.
        if let lat = try container.decodeIfPresent(Double.self, forKey: .areaLat),
           let lng = try container.decodeIfPresent(Double.self, forKey: .areaLng),
           let radius = try container.decodeIfPresent(Int.self, forKey: .areaRadius) {
            area = SeedArea(center: CLLocationCoordinate2D(latitude: lat, longitude: lng), radiusMeters: Double(radius))
        }
    }

    /// The server's rounding (035): 100 m steps under 10 km, whole
    /// kilometres to 100 km, 10 km steps beyond, never below 100 m.
    static func coarseDistance(_ metres: CLLocationDistance) -> Int {
        let step: Double = metres < 10_000 ? 100 : metres < 100_000 ? 1_000 : 10_000
        return max(100, Int((metres / step).rounded() * step))
    }

    static func coarsened(metres: CLLocationDistance, azimuth degrees: Double) -> NearestSeed {
        NearestSeed(distanceMeters: coarseDistance(metres), bearing: CompassPoint(degrees: degrees))
    }

    /// "400 m", "2.4 km", "12 km", through the app's one distance
    /// formatter; the rounding already happened on the server. A whole
    /// kilometre reads "1 km" as the compass does on board 03, not "1.0 km".
    func distanceText(locale: Locale = .current) -> String {
        guard distanceMeters >= 1_000, distanceMeters.isMultiple(of: 1_000) else {
            return DistanceText.format(Double(distanceMeters), locale: locale)
        }
        return (distanceMeters / 1_000).formatted(.number.grouping(.automatic).locale(locale)) + " km"
    }

}

/// The ~150 m cell the nearest seed is in (033). The grid is fixed to the
/// world, so asking again teaches nothing new about the seed's spot.
struct SeedArea: Equatable {
    var center: CLLocationCoordinate2D
    var radiusMeters: Double

    static func == (lhs: SeedArea, rhs: SeedArea) -> Bool {
        lhs.center.latitude == rhs.center.latitude && lhs.center.longitude == rhs.center.longitude
            && lhs.radiusMeters == rhs.radiusMeters
    }

    /// `meadow_area_cell` (033), for the demo world: rows of 150 m of
    /// latitude, each cut into 150 m of longitude at the row's centre.
    static func cell(containing point: CLLocationCoordinate2D) -> SeedArea {
        let latStep = 150 / 111_320.0
        let centerLat = ((point.latitude / latStep).rounded(.down) + 0.5) * latStep
        let lngStep = 150 / (111_320.0 * max(cos(centerLat * .pi / 180), 0.01))
        let centerLng = ((point.longitude / lngStep).rounded(.down) + 0.5) * lngStep
        return SeedArea(center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLng), radiusMeters: 75)
    }
}

/// One of eight compass points, as `nearest_seed` sends them.
enum CompassPoint: String, CaseIterable, Decodable {
    case north = "N", northEast = "NE", east = "E", southEast = "SE"
    case south = "S", southWest = "SW", west = "W", northWest = "NW"

    /// The point whose 45 degree slice holds `degrees` (0 = north, clockwise).
    init(degrees: Double) {
        let normalised = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let index = Int((normalised + 22.5) / 45) % 8
        self = Self.allCases[index]
    }

    /// Degrees clockwise from north, for pointing an arrow.
    var degrees: Double { Double(Self.allCases.firstIndex(of: self) ?? 0) * 45 }

    var name: String {
        switch self {
        case .north:     return "north"
        case .northEast: return "north-east"
        case .east:      return "east"
        case .southEast: return "south-east"
        case .south:     return "south"
        case .southWest: return "south-west"
        case .west:      return "west"
        case .northWest: return "north-west"
        }
    }

    /// Initial great-circle bearing from `origin` to `target`, in degrees
    /// clockwise from north. What PostGIS `st_azimuth` gives the server.
    static func azimuth(from origin: CLLocationCoordinate2D, to target: CLLocationCoordinate2D) -> Double {
        let lat1 = origin.latitude * .pi / 180
        let lat2 = target.latitude * .pi / 180
        let deltaLon = (target.longitude - origin.longitude) * .pi / 180
        let east = sin(deltaLon) * cos(lat2)
        let north = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLon)
        return atan2(east, north) * 180 / .pi
    }
}

/// What the empty map knows about the closest seed.
enum NearestSeedHint: Equatable {
    /// Not asked yet: show nothing rather than a guess.
    case unknown
    /// No uncollected seed anywhere (035; 021 and 033 stopped at 25 km).
    case nothingNearby
    case seed(NearestSeed)
    /// Just collected the seed the last answer may have meant, and no new
    /// answer yet: point nowhere rather than at a seed already picked up.
    case searching

    init(_ nearest: NearestSeed?) {
        self = nearest.map(Self.seed) ?? .nothingNearby
    }

    /// What to keep showing once a seed at `collected` is picked up. The
    /// last answer stays only when it is provably another seed: its area
    /// (033's fixed grid cell) is not the collected seed's cell. Without an
    /// area (within the collect radius, or a server before 033) it may be
    /// this very seed, so the compass searches until the next answer.
    func afterCollecting(at collected: CLLocationCoordinate2D?) -> NearestSeedHint {
        switch self {
        case .seed(let nearest):
            guard let area = nearest.area, let collected,
                  area != SeedArea.cell(containing: collected) else { return .searching }
            return self
        case .unknown, .nothingNearby, .searching:
            return self
        }
    }

    /// What a lookup's outcome leaves on screen: a new answer replaces the
    /// old; a refusal (MW429) or failure keeps the last good one, so the
    /// compass never blanks to "none" for a hiccup.
    func updated(with result: Result<NearestSeed?, Error>) -> NearestSeedHint {
        switch result {
        case .success(let nearest): NearestSeedHint(nearest)
        case .failure: self
        }
    }
}

/// How often the app may ask. The server allows 120 an hour (035) and
/// refuses the rest. The app asks at most every 30 s, except straight after
/// a collect; and never more than `hourlyBudget` in any hour, so the
/// collect exception cannot push it past the server's limit.
enum NearestSeedPolicy {
    static let minimumInterval: TimeInterval = 30
    /// Under the server's 120, with room for a clock skew or a retry.
    static let hourlyBudget = 110

    /// - Parameters:
    ///   - asked: when the app asked, any order; older than an hour is ignored.
    ///   - afterCollect: a seed was just collected, so the 30 s wait is skipped.
    static func shouldAsk(asked: [Date], afterCollect: Bool = false, now: Date = .now) -> Bool {
        let lastHour = asked.filter { now.timeIntervalSince($0) < 3600 }
        guard lastHour.count < hourlyBudget else { return false }
        if afterCollect { return true }
        guard let last = lastHour.max() else { return true }
        return now.timeIntervalSince(last) >= minimumInterval
    }

    /// `asked` without the times older than an hour, so the list stays small.
    static func pruned(_ asked: [Date], now: Date = .now) -> [Date] {
        asked.filter { now.timeIntervalSince($0) < 3600 }
    }
}
