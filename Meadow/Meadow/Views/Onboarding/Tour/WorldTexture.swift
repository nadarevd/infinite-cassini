import MapKit
import UIKit

/// The globe's skin: MapKit imagery of the whole world, reprojected.
///
/// Held for the process because the tour can be re-entered, and because this is
/// the only part of the closing scene that can be slow.
@MainActor
enum WorldTexture {
    private static var cached: UIImage?
    private static var inFlight: Task<UIImage?, Never>?

    /// Where the composed texture is kept between launches.
    ///
    /// Caches, not Application Support: it is nine map snapshots away from
    /// being regenerated, so the system is welcome to reclaim it under
    /// pressure. What it must not do is cost the tour a blank globe every
    /// single launch, which an in-memory cache alone guaranteed — the tour
    /// gives it two scenes of runway, and on a slow connection nine snapshots
    /// do not finish in two scenes.
    private static var diskURL: URL? {
        guard let caches = try? FileManager.default.url(for: .cachesDirectory,
                                                        in: .userDomainMask,
                                                        appropriateFor: nil, create: true)
        else { return nil }
        // Versioned, so changing how the texture is composed does not leave
        // everybody looking at the old one forever.
        return caches.appending(path: "meadow-world-texture-v1.jpg")
    }

    static func load() async -> UIImage? {
        if let cached { return cached }
        if let inFlight { return await inFlight.value }

        let task = Task<UIImage?, Never> {
            // Disk first. The world does not change, so a texture composed on
            // any previous launch is still correct.
            if let url = diskURL,
               let data = try? Data(contentsOf: url),
               let image = UIImage(data: data) {
                cached = image
                inFlight = nil
                return image
            }

            let map = await build()
            cached = map
            inFlight = nil

            if let map, let url = diskURL,
               let data = map.jpegData(compressionQuality: 0.85) {
                // JPEG, and off the main actor: this is a large image and the
                // encode is not worth a hitch on the frame that reveals it.
                // Failing to write costs a slow first globe next launch and
                // nothing else, so the error is not worth surfacing.
                Task.detached(priority: .utility) { try? data.write(to: url, options: .atomic) }
            }
            return map
        }
        inFlight = task
        return await task.value
    }

    /// Starts composing the texture without waiting for it.
    ///
    /// For callers that want the work underway rather than the result — the
    /// tour reaches the globe several scenes after it can afford to start.
    static func warm() {
        guard cached == nil, inFlight == nil else { return }
        Task { _ = await load() }
    }

    /// The latitude Web Mercator stops at, where the projection runs to infinity.
    private nonisolated static let mercatorLimit = 85.05112877980659

    /// Mercator's own vertical coordinate, as a fraction of the world from the
    /// north edge (0) to the south edge (1).
    private nonisolated static func mercatorFraction(ofLatitude degrees: Double) -> Double {
        let latitude = degrees * .pi / 180
        return 0.5 - log(tan(.pi / 4 + latitude / 2)) / (2 * .pi)
    }

    // MARK: Tiles

    /// One snapshot, with the mapping from world position into its pixels.
    private struct Tile {
        var pixels: [UInt8]
        var width: Int
        var height: Int
        /// Pixel x of longitude −180, and pixels per 360° of longitude.
        var originX: Double
        var spanX: Double
        /// Pixel y of Mercator fraction 0, and pixels across the whole fraction.
        var originY: Double
        var spanY: Double

        /// MapKit stamps "Apple Maps" into the bottom-left of every snapshot.
        /// It is required attribution on a map, but composited into a texture
        /// it is just a logo printed across the Pacific, so the strip holding
        /// it is not sampled — the overlap with the tile below covers it.
        var usableHeight: Double { Double(height) * 0.88 }

        func point(u: Double, m: Double) -> (x: Double, y: Double) {
            (originX + u * spanX, originY + m * spanY)
        }

        /// How far inside the usable area a point falls. Negative is outside.
        func margin(x: Double, y: Double) -> Double {
            min(x, Double(width) - 1 - x, y, usableHeight - 1 - y)
        }
    }

    /// MapKit will not zoom a snapshot out past half the world on each axis —
    /// asked for `MKMapRect.world` it silently returns the middle quarter, at
    /// every size — so the world is taken in pieces.
    ///
    /// Three across and three down rather than a plain 2×2: the pieces have to
    /// overlap, or the attribution strip cropped off each one would leave a
    /// blank band through the map.
    private static func worldTiles() async -> [Tile] {
        let world = MKMapRect.world
        let side = world.size.width / 2
        let step = world.size.width / 4
        let rects = (0..<3).flatMap { row in
            (0..<3).map { column in
                MKMapRect(x: Double(column) * step, y: Double(row) * step,
                          width: side, height: side)
            }
        }

        // Three at a time, not nine. MapKit serves the live map and the
        // snapshotter from the same place, and a burst of nine was enough to
        // make the tour's opening map give up and fall back to its placeholder.
        let maxConcurrent = 3
        return await withTaskGroup(of: Tile?.self) { group in
            var tiles: [Tile] = []
            var next = 0
            while next < min(maxConcurrent, rects.count) {
                let rect = rects[next]
                group.addTask { await tile(of: rect) }
                next += 1
            }
            while let finished = await group.next() {
                if let finished { tiles.append(finished) }
                if next < rects.count {
                    let rect = rects[next]
                    group.addTask { await tile(of: rect) }
                    next += 1
                }
            }
            return tiles
        }
    }

    private static func tile(of rect: MKMapRect) async -> Tile? {
        let options = MKMapSnapshotter.Options()
        options.mapRect = rect
        // Half the world is exactly the widest view a snapshot gives, so this
        // comes back honoured rather than clamped.
        options.size = CGSize(width: 256, height: 256)
        options.traitCollection = UITraitCollection(userInterfaceStyle: .dark)
        options.showsBuildings = false

        let configuration = MKStandardMapConfiguration(elevationStyle: .flat,
                                                       emphasisStyle: .muted)
        configuration.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = configuration

        let snapshot: MKMapSnapshotter.Snapshot? = await withCheckedContinuation { continuation in
            MKMapSnapshotter(options: options).start(with: .global(qos: .userInitiated)) { snapshot, _ in
                continuation.resume(returning: snapshot)
            }
        }
        guard let snapshot else { return nil }
        return unpack(snapshot, requested: rect)
    }

    /// Pulls the pixels out and asks the snapshot where the world lands in them.
    ///
    /// The two reference points are taken from inside the requested rect, never
    /// from fixed coordinates: a probe outside the tile can come back wrapped
    /// around the antimeridian, which silently mirrors the whole mapping.
    private nonisolated static func unpack(_ snapshot: MKMapSnapshotter.Snapshot,
                                           requested rect: MKMapRect) -> Tile? {
        guard let image = snapshot.image.cgImage else { return nil }
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(data: &pixels, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: space, bitmapInfo: info) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        let worldSide = MKMapRect.world.size.width
        func probe(_ fraction: Double) -> (u: Double, m: Double, point: CGPoint) {
            let mapPoint = MKMapPoint(x: rect.origin.x + rect.size.width * fraction,
                                      y: rect.origin.y + rect.size.height * fraction)
            return (mapPoint.x / worldSide, mapPoint.y / worldSide,
                    snapshot.point(for: mapPoint.coordinate))
        }
        let near = probe(0.25), far = probe(0.75)
        guard far.u != near.u, far.m != near.m else { return nil }

        // `point(for:)` works in points; the image behind it is Retina.
        let scale = snapshot.image.scale
        let spanX = (far.point.x - near.point.x) * scale / (far.u - near.u)
        let spanY = (far.point.y - near.point.y) * scale / (far.m - near.m)

        return Tile(pixels: pixels, width: width, height: height,
                    originX: near.point.x * scale - near.u * spanX, spanX: spanX,
                    originY: near.point.y * scale - near.m * spanY, spanY: spanY)
    }

    // MARK: Reprojection

    private nonisolated static let textureSize = (width: 1024, height: 512)

    private static func build() async -> UIImage? {
        let tiles = await worldTiles()
        guard !tiles.isEmpty else { return nil }
        return compose(tiles: tiles)
    }

    /// Mercator to equirectangular.
    ///
    /// `SCNSphere` maps its texture with latitude running linearly down the
    /// image; MapKit is Mercator, where latitude runs as `ln(tan(π/4 + φ/2))`.
    /// Wrapped on unchanged the continents stretch toward the poles and every
    /// marker sits north of the city it belongs to.
    ///
    /// Mercator stops at ±85.05°, so rows past it clamp to the last one — polar
    /// ice smeared over the caps, which is what is there anyway.
    private nonisolated static func compose(tiles: [Tile]) -> UIImage? {
        let (width, height) = textureSize
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        var map = [UInt8](repeating: 255, count: width * height * 4)

        for row in 0..<height {
            let latitude = (0.5 - (Double(row) + 0.5) / Double(height)) * 180
            let m = min(max(mercatorFraction(ofLatitude:
                min(max(latitude, -mercatorLimit), mercatorLimit)), 0), 1)
            for column in 0..<width {
                let u = (Double(column) + 0.5) / Double(width)
                guard let colour = sample(tiles, u: u, m: m) else { continue }
                let d = (row * width + column) * 4
                map[d] = colour.0; map[d + 1] = colour.1; map[d + 2] = colour.2
            }
        }

        guard let context = CGContext(data: &map, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: space, bitmapInfo: info),
              let image = context.makeImage() else { return nil }
        return UIImage(cgImage: image)
    }

    /// The colour at one world position, from whichever tile holds it most
    /// comfortably. Falls back to the nearest tile's edge so a seam can never
    /// punch a hole through the planet.
    private nonisolated static func sample(_ tiles: [Tile],
                                           u: Double, m: Double) -> (UInt8, UInt8, UInt8)? {
        var best: (tile: Tile, x: Int, y: Int, margin: Double)?
        for tile in tiles {
            let point = tile.point(u: u, m: m)
            let margin = tile.margin(x: point.x, y: point.y)
            guard best == nil || margin > best!.margin else { continue }
            let x = Int(min(max(point.x, 0), Double(tile.width - 1)))
            let y = Int(min(max(point.y, 0), tile.usableHeight - 1))
            best = (tile, x, y, margin)
        }
        guard let best else { return nil }
        let i = (best.y * best.tile.width + best.x) * 4
        return (best.tile.pixels[i], best.tile.pixels[i + 1], best.tile.pixels[i + 2])
    }

}
