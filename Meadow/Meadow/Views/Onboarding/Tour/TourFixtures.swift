import Foundation
import CoreLocation
import UIKit

/// The world the tour demonstrates.
///
/// These are real `Seed` values, not a parallel model, so the tour renders
/// through the app's own `SeedMarkerView`, `SeedRowView` and `ArtworkView` —
/// restyle a marker and the tour follows automatically. Cover art is generated
/// on first use and written to a temp file, which lets `ArtworkView` load it
/// exactly as it would a remote cover, with no bundled assets and no network.
enum TourFixtures {

    /// The seed the tour orbits and opens. Planted at the foot of the tower.
    static let anchor = CLLocationCoordinate2D(latitude: 43.6426, longitude: -79.3871)

    private static let planter = UUID(uuidString: "70000000-0000-4000-8000-000000000001")!

    private struct Blueprint {
        /// Asset name for a real cover, if one has been dropped in.
        var asset: String
        var title: String
        var artist: String
        var genre: String
        var top: (Double, Double, Double)
        var bottom: (Double, Double, Double)
        /// Metres east/north of the anchor.
        var offset: (Double, Double)
        var pickUps: Int
        var likes: Int
    }

    private static let blueprints: [Blueprint] = [
        .init(asset: "TourArtLoveMaze", title: "Love Maze", artist: "BTS", genre: "K-Pop",
              top: (0.85, 0.16, 0.24), bottom: (0.36, 0.05, 0.12),
              offset: (0, 0), pickUps: 14, likes: 6),
        .init(asset: "TourArtPinkWhite", title: "Pink + White", artist: "Frank Ocean", genre: "R&B",
              top: (0.96, 0.72, 0.55), bottom: (0.72, 0.36, 0.30),
              offset: (120, 60), pickUps: 9, likes: 4),
        .init(asset: "TourArtSeaOfCloud", title: "sea of cloud", artist: "Nujabes", genre: "Hip-Hop",
              top: (0.24, 0.44, 0.72), bottom: (0.07, 0.14, 0.32),
              offset: (-140, 90), pickUps: 21, likes: 11),
        .init(asset: "TourArtCrazyForm", title: "Crazy Form", artist: "ATEEZ", genre: "K-Pop",
              top: (0.92, 0.24, 0.44), bottom: (0.42, 0.08, 0.26),
              offset: (80, -130), pickUps: 5, likes: 2),
        .init(asset: "TourArtNightjob", title: "Nightjob", artist: "Bas", genre: "Hip-Hop",
              top: (0.20, 0.22, 0.26), bottom: (0.05, 0.05, 0.07),
              offset: (-90, -70), pickUps: 3, likes: 1),
    ]

    /// Every seed in the demo world. The first is the one on the tower.
    static let seeds: [Seed] = blueprints.enumerated().map { index, blueprint in
        let coordinate = offset(anchor, east: blueprint.offset.0, north: blueprint.offset.1)
        return Seed(
            id: UUID(uuidString: String(format: "70000000-0000-4000-8000-%012d", index + 10))!,
            planterID: planter,
            track: MusicTrack(
                provider: .previewCatalog,
                providerTrackID: "tour-\(index)",
                title: blueprint.title,
                artistName: blueprint.artist,
                albumName: nil,
                artworkURL: artworkURL(for: index, blueprint: blueprint),
                previewURL: nil,
                genre: blueprint.genre,
                durationMillis: nil,
                externalURL: nil),
            message: index == 0 ? "Played this on the way up. Felt right." : nil,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            createdAt: .now.addingTimeInterval(-Double(index + 1) * 3600),
            expiresAt: .now.addingTimeInterval(Double(6 - index) * 86400),
            pickUpCount: blueprint.pickUps,
            likeCount: blueprint.likes,
            commentCount: index == 0 ? 3 : 0,
            isCollectedByMe: index > 2,
            isLikedByMe: false,
            collectedAt: index > 2 ? .now.addingTimeInterval(-Double(index) * 5400) : nil)
    }

    static var hero: Seed { seeds[0] }

    /// Where the closing scene scatters seeds across the globe.
    ///
    /// Every one is a city centre. Points were picked on land on purpose — a
    /// marker floating in the middle of an ocean reads as a bug, not as reach —
    /// and spread across six continents so the rotation always has something
    /// coming into view.
    static let worldCities: [CLLocationCoordinate2D] = [
        .init(latitude:  43.65, longitude:  -79.38),   // Toronto
        .init(latitude:  40.71, longitude:  -74.01),   // New York
        .init(latitude:  41.88, longitude:  -87.63),   // Chicago
        .init(latitude:  34.05, longitude: -118.24),   // Los Angeles
        .init(latitude:  49.28, longitude: -123.12),   // Vancouver
        .init(latitude:  19.43, longitude:  -99.13),   // Mexico City
        .init(latitude:   4.71, longitude:  -74.07),   // Bogota
        .init(latitude: -12.05, longitude:  -77.04),   // Lima
        .init(latitude: -23.55, longitude:  -46.63),   // Sao Paulo
        .init(latitude: -34.60, longitude:  -58.38),   // Buenos Aires
        .init(latitude:  51.51, longitude:   -0.13),   // London
        .init(latitude:  48.86, longitude:    2.35),   // Paris
        .init(latitude:  52.52, longitude:   13.40),   // Berlin
        .init(latitude:  40.42, longitude:   -3.70),   // Madrid
        .init(latitude:  59.33, longitude:   18.07),   // Stockholm
        .init(latitude:  41.01, longitude:   28.98),   // Istanbul
        .init(latitude:  55.76, longitude:   37.62),   // Moscow
        .init(latitude:  30.04, longitude:   31.24),   // Cairo
        .init(latitude:  33.57, longitude:   -7.59),   // Casablanca
        .init(latitude:   6.52, longitude:    3.38),   // Lagos
        .init(latitude:  -1.29, longitude:   36.82),   // Nairobi
        .init(latitude: -26.20, longitude:   28.05),   // Johannesburg
        .init(latitude:  25.20, longitude:   55.27),   // Dubai
        .init(latitude:  19.08, longitude:   72.88),   // Mumbai
        .init(latitude:  28.61, longitude:   77.21),   // Delhi
        .init(latitude:  13.76, longitude:  100.50),   // Bangkok
        .init(latitude:   1.35, longitude:  103.82),   // Singapore
        .init(latitude:  -6.21, longitude:  106.85),   // Jakarta
        .init(latitude:  31.23, longitude:  121.47),   // Shanghai
        .init(latitude:  37.57, longitude:  126.98),   // Seoul
        .init(latitude:  35.68, longitude:  139.65),   // Tokyo
        .init(latitude: -33.87, longitude:  151.21),   // Sydney
        .init(latitude: -36.85, longitude:  174.76),   // Auckland
    ]

    /// Seeds shown in the garden scene — newest first, as the real garden does.
    static var collected: [Seed] {
        // Cycled so the list fills the phone rather than trailing into space.
        let ordered = seeds.filter(\.isCollectedByMe) + seeds.prefix(3)
        return ordered + ordered.prefix(3)
    }

    // MARK: - Generated cover art

    private static let cacheDirectory: URL = {
        let base = FileManager.default.temporaryDirectory.appending(path: "MeadowTourArt", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }()

    /// Hands back a file URL for the cover, so `ArtworkView` treats it like any
    /// other artwork. A real cover dropped into the asset catalog wins; failing
    /// that a two-tone one is generated, so the tour never has a hole in it.
    private static func artworkURL(for index: Int, blueprint: Blueprint) -> URL? {
        // The asset catalog is consulted before the cache: art dropped in after
        // a run that generated a placeholder must not stay shadowed by it. The
        // copy is rewritten every launch so replacing a cover takes effect.
        if let supplied = UIImage(named: blueprint.asset),
           let data = supplied.jpegData(compressionQuality: 0.95) {
            let real = cacheDirectory.appending(path: "tour-\(index).jpg")
            try? data.write(to: real, options: .atomic)
            return real
        }

        let url = cacheDirectory.appending(path: "tour-\(index).png")
        if FileManager.default.fileExists(atPath: url.path) { return url }

        let size = CGSize(width: 240, height: 240)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true

        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let cg = context.cgContext
            let colors = [
                UIColor(red: blueprint.top.0, green: blueprint.top.1, blue: blueprint.top.2, alpha: 1).cgColor,
                UIColor(red: blueprint.bottom.0, green: blueprint.bottom.1, blue: blueprint.bottom.2, alpha: 1).cgColor,
            ] as CFArray

            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: .zero,
                                      end: CGPoint(x: size.width, y: size.height),
                                      options: [])
            }

            // A soft highlight so covers don't read as flat swatches.
            cg.setFillColor(UIColor.white.withAlphaComponent(0.10).cgColor)
            cg.fillEllipse(in: CGRect(x: -40, y: -60, width: 220, height: 220))
        }

        try? image.pngData()?.write(to: url, options: .atomic)
        return url
    }

    /// Moves a coordinate by a metre offset — good enough at city scale.
    private static func offset(_ coordinate: CLLocationCoordinate2D,
                               east: Double, north: Double) -> CLLocationCoordinate2D {
        let latitude = coordinate.latitude + (north / 111_320)
        let longitude = coordinate.longitude + (east / (111_320 * cos(coordinate.latitude * .pi / 180)))
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
