import Foundation
import CoreLocation

/// Where the closest seed is, roughly, for the empty map: "The nearest seed is
/// 2.4 km away", and which way.
///
/// Deliberately coarse. The server (`nearest_seed`, 021) rounds the distance
/// and gives one of eight compass points, so the answer helps somebody choose
/// a direction to walk and cannot be used to find a seed's spot. `MockBackend`
/// coarsens with the same rules through `coarsened(metres:azimuth:)`.
struct NearestSeed: Equatable, Decodable {
    var distanceMeters: Int
    var bearing: CompassPoint

    enum CodingKeys: String, CodingKey {
        case distanceMeters = "distance_m"
        case bearing
    }

    /// The server's rounding: 100 m steps under 10 km, whole kilometres
    /// beyond, never below 100 m.
    static func coarseDistance(_ metres: CLLocationDistance) -> Int {
        let rounded = metres < 10_000 ? (metres / 100).rounded() * 100 : (metres / 1_000).rounded() * 1_000
        return max(100, Int(rounded))
    }

    static func coarsened(metres: CLLocationDistance, azimuth degrees: Double) -> NearestSeed {
        NearestSeed(distanceMeters: coarseDistance(metres), bearing: CompassPoint(degrees: degrees))
    }

    /// "400 m", "2.4 km", "12 km". Uses the person's locale for the decimal
    /// separator; the rounding already happened on the server.
    func distanceText(locale: Locale = .current) -> String {
        if distanceMeters < 1_000 { return "\(distanceMeters) m" }
        let kilometres = Double(distanceMeters) / 1_000
        let digits = distanceMeters < 10_000 ? 1 : 0
        return kilometres.formatted(.number.precision(.fractionLength(digits)).locale(locale)) + " km"
    }

    var headline: String { "The nearest seed is \(distanceText()) away" }

    var directionText: String { "Head \(bearing.name)" }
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
    /// Nothing findable within 25 km.
    case nothingNearby
    case seed(NearestSeed)

    init(_ nearest: NearestSeed?) {
        self = nearest.map(Self.seed) ?? .nothingNearby
    }
}

/// How often the app may ask. The server allows 20 an hour (021) and refuses
/// the rest; asking at most every three minutes stays inside that however
/// much somebody walks or reopens the map.
enum NearestSeedPolicy {
    static let minimumInterval: TimeInterval = 180

    static func shouldAsk(lastAskedAt: Date?, now: Date = .now) -> Bool {
        guard let lastAskedAt else { return true }
        return now.timeIntervalSince(lastAskedAt) >= minimumInterval
    }
}
