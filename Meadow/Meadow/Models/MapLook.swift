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
/// answer it too. `meadow` (shown as "Simplified"; the raw value stays so
/// saved settings survive the rename) is the closest thing to a house style
/// available natively — muted emphasis strips Apple's saturation, which reads
/// far more designed than the default and lets the green markers carry the
/// colour. `custom` is the same muted map under a wash of a `MapTint`.
enum MapLook: String, CaseIterable, Identifiable, Codable, Sendable {
    case meadow
    case custom
    case standard
    case hybrid
    case satellite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meadow:    return "Simplified"
        case .custom:    return "Custom"
        case .standard:  return "Standard"
        case .hybrid:    return "Hybrid"
        case .satellite: return "Satellite"
        }
    }

    var detail: String {
        switch self {
        case .meadow:    return "Quietened streets, so the seeds are the only colour."
        case .custom:    return "Quietened streets under a colour you choose."
        case .standard:  return "Apple Maps as it comes."
        case .hybrid:    return "Photography with street names over it."
        case .satellite: return "Photography alone."
        }
    }

    var symbol: String {
        switch self {
        case .meadow:    return "leaf.fill"
        case .custom:    return "paintpalette.fill"
        case .standard:  return "map.fill"
        case .hybrid:    return "globe.americas.fill"
        case .satellite: return "mountain.2.fill"
        }
    }

    /// Elevation stays realistic everywhere so the 3D tilt keeps working
    /// whichever look is chosen.
    func style(elevation: MapStyle.Elevation) -> MapStyle {
        switch self {
        case .meadow, .custom:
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

/// The colour washed over the `custom` map. Stored as its index, so a later
/// build that drops or adds a swatch decodes an unknown one to the default.
/// Each swatch is a light and a dark colour, picked by the colour scheme.
enum MapTint: Int, CaseIterable, Identifiable, Codable, Sendable {
    case sage, mist, sand, lavender, blush

    var id: Int { rawValue }

    private var swatch: (light: Swatch, dark: Swatch) {
        switch self {
        case .sage:     return (Swatch("Sage", 0xA8C3A0), Swatch("Pine", 0x1F3A2B))
        case .mist:     return (Swatch("Mist", 0xA9BCCB), Swatch("Midnight", 0x1C2A3E))
        case .sand:     return (Swatch("Sand", 0xD9C3A5), Swatch("Umber", 0x3D2B22))
        case .lavender: return (Swatch("Lavender", 0xBDB2D6), Swatch("Plum", 0x33243F))
        case .blush:    return (Swatch("Blush", 0xE3B8B2), Swatch("Rosewood", 0x3E2429))
        }
    }

    func name(in scheme: ColorScheme) -> String {
        scheme == .dark ? swatch.dark.name : swatch.light.name
    }

    func color(in scheme: ColorScheme) -> Color {
        scheme == .dark ? swatch.dark.color : swatch.light.color
    }

    /// The swatch in the picker. The dark tints vanish on a dark menu, so
    /// their chips are drawn a step lighter than the wash they choose.
    func chip(in scheme: ColorScheme) -> Color {
        scheme == .dark ? color(in: .dark).mix(with: .white, by: 0.3) : color(in: .light)
    }

    /// How strongly the wash covers the map: enough to colour it, light
    /// enough that street names stay readable through it.
    static func washOpacity(in scheme: ColorScheme) -> Double {
        scheme == .dark ? 0.5 : 0.35
    }

    /// The whole Web Mercator world, the edge of the map MapKit can draw.
    /// Points every 90° so no edge is long enough to be read as the short way
    /// round the antimeridian.
    static let world: [CLLocationCoordinate2D] = {
        let edge = 85.05
        let longitudes: [Double] = [-180, -90, 0, 90, 180]
        return longitudes.map { CLLocationCoordinate2D(latitude: edge, longitude: $0) }
            + longitudes.reversed().map { CLLocationCoordinate2D(latitude: -edge, longitude: $0) }
    }()

    private struct Swatch {
        let name: String
        let color: Color

        init(_ name: String, _ hex: UInt32) {
            self.name = name
            color = Color(red: Double(hex >> 16 & 0xFF) / 255,
                          green: Double(hex >> 8 & 0xFF) / 255,
                          blue: Double(hex & 0xFF) / 255)
        }
    }
}

/// The `custom` look's colour: one polygon over the whole world, drawn above
/// the roads and below the labels. A polygon rather than `.colorMultiply` on
/// the `Map`, which would tint the seed markers and the user dot too.
struct MapWash: MapContent {
    let tint: MapTint
    let scheme: ColorScheme

    var body: some MapContent {
        MapPolygon(coordinates: MapTint.world)
            .foregroundStyle(tint.color(in: scheme).opacity(MapTint.washOpacity(in: scheme)))
            .mapOverlayLevel(level: .aboveRoads)
    }
}
