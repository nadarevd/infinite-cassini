import SwiftUI
import MapKit

/// How the map is drawn.
///
/// **On custom map styles.** MapKit exposes no stylesheet for Apple's own
/// tiles — there is no equivalent of a Mapbox style JSON, and nothing in
/// `MKMapConfiguration` reaches the colours. A Pokémon-Go-style basemap is
/// reachable only by replacing the tiles outright with `MKTileOverlay` and a
/// third-party vendor, which means a UIKit `MKMapView`, a tile bill,
/// attribution, and an offline story. That is a real project, not a setting.
///
/// So this enum is deliberately shaped to make that a later *case* rather than
/// a later rewrite: every look answers `style`, and a tile-backed one would
/// answer it too. `meadow` is the closest thing to a house style available
/// natively — muted emphasis strips Apple's saturation, which reads far more
/// designed than the default and lets the green markers carry the colour.
enum MapLook: String, CaseIterable, Identifiable, Codable, Sendable {
    case meadow
    case standard
    case hybrid
    case satellite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meadow:    return "Meadow"
        case .standard:  return "Standard"
        case .hybrid:    return "Hybrid"
        case .satellite: return "Satellite"
        }
    }

    var detail: String {
        switch self {
        case .meadow:    return "Quietened streets, so the seeds are the only colour."
        case .standard:  return "Apple Maps as it comes."
        case .hybrid:    return "Photography with street names over it."
        case .satellite: return "Photography alone."
        }
    }

    var symbol: String {
        switch self {
        case .meadow:    return "leaf.fill"
        case .standard:  return "map.fill"
        case .hybrid:    return "globe.americas.fill"
        case .satellite: return "mountain.2.fill"
        }
    }

    /// Elevation stays realistic everywhere so the 3D tilt keeps working
    /// whichever look is chosen.
    func style(elevation: MapStyle.Elevation) -> MapStyle {
        switch self {
        case .meadow:
            return .standard(elevation: elevation, emphasis: .muted,
                             pointsOfInterest: .excludingAll, showsTraffic: false)
        case .standard:
            return .standard(elevation: elevation, emphasis: .automatic,
                             pointsOfInterest: .excludingAll, showsTraffic: false)
        case .hybrid:
            return .hybrid(elevation: elevation, pointsOfInterest: .excludingAll,
                           showsTraffic: false)
        case .satellite:
            return .imagery(elevation: elevation)
        }
    }

    /// Imagery is dark whatever the system is set to, so anything drawn over
    /// the map has to follow the map rather than the device.
    var prefersLightContent: Bool {
        self == .hybrid || self == .satellite
    }
}
