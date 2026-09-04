import SwiftUI
import SceneKit
import MapKit

/// A slowly turning Earth with a seed planted in every city the tour reaches.
///
/// MapKit has no globe. `MKMapView` is flat Mercator at every altitude — asked
/// for a camera 40,000km up it still draws a regional map, and 120,000km draws
/// the same thing — so the closing scene builds its own. The sphere is
/// SceneKit; the texture is a MapKit world snapshot taken at runtime and
/// resampled from Mercator to equirectangular, so no picture of the Earth is
/// shipped in the bundle.
struct TourGlobeView: UIViewRepresentable {
    var cities: [CLLocationCoordinate2D]
    var isSpinning: Bool

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        // The starfield behind it is SwiftUI, so the globe has to be cut out.
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling2X
        view.isUserInteractionEnabled = false
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.cameraNode
        context.coordinator.view = view
        context.coordinator.setSpinning(isSpinning)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.setSpinning(isSpinning)
    }

    static func dismantleUIView(_ view: SCNView, coordinator: Coordinator) {
        view.isPlaying = false
        view.scene = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator(cities: cities) }

    @MainActor
    final class Coordinator {
        let scene = SCNScene()
        let cameraNode = SCNNode()
        weak var view: SCNView?

        private let globe = SCNNode()
        private let surface = SCNMaterial()
        private var spinning = false

        init(cities: [CLLocationCoordinate2D]) {
            let sphere = SCNSphere(radius: 1)
            // The default 24 segments show as a faceted silhouette at this size.
            sphere.segmentCount = 96
            // Stands in until the snapshot lands, and stays put if it never
            // does: an ocean-blue ball still reads as a planet.
            surface.diffuse.contents = UIColor(red: 0.05, green: 0.11, blue: 0.24, alpha: 1)
            surface.diffuse.wrapS = .repeat
            surface.lightingModel = .lambert
            surface.locksAmbientWithDiffuse = true
            sphere.materials = [surface]
            globe.geometry = sphere
            // Open over the Atlantic. Longitude 0 faces the camera unrotated,
            // so this brings the Americas, Europe and Africa — and most of the
            // seeds — into view at once, rather than opening on empty Pacific.
            globe.eulerAngles.y = 35 * .pi / 180

            // Axial tilt lives on a parent so the globe can spin about plain
            // local Y and still turn about a tilted axis.
            let axis = SCNNode()
            axis.eulerAngles.z = -23.4 * .pi / 180
            axis.addChildNode(globe)
            scene.rootNode.addChildNode(axis)

            cameraNode.camera = {
                let camera = SCNCamera()
                camera.fieldOfView = 44
                // The phone mock is tall and narrow; without this the globe is
                // sized against the height and overflows the sides.
                camera.projectionDirection = .horizontal
                camera.zNear = 0.1
                camera.zFar = 100
                return camera
            }()
            cameraNode.position = SCNVector3(0, 0.42, 3.3)
            cameraNode.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(cameraNode)

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            // Very high, and the sun correspondingly low. A realistic
            // terminator puts half the planet — and half the seeds — in the
            // dark; this is a diagram, so it stays legible all the way round,
            // with just enough directional light to keep the sphere round.
            ambient.light?.color = UIColor(white: 0.92, alpha: 1)
            scene.rootNode.addChildNode(ambient)

            let sun = SCNNode()
            sun.light = SCNLight()
            sun.light?.type = .directional
            sun.light?.color = UIColor(white: 0.45, alpha: 1)
            sun.position = SCNVector3(3, 2, 4)
            sun.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(sun)

            Task { [weak self] in
                guard let skin = await WorldTexture.load(cities: cities) else { return }
                self?.surface.diffuse.contents = skin.surface
                self?.surface.emission.contents = skin.glow
            }
        }

        func setSpinning(_ on: Bool) {
            guard on != spinning else { return }
            spinning = on
            view?.isPlaying = on
            if on {
                globe.runAction(.repeatForever(
                    .rotate(by: .pi * 2, around: SCNVector3(0, 1, 0), duration: 96)),
                    forKey: "spin")
            } else {
                globe.removeAction(forKey: "spin")
            }
        }
    }
}

// MARK: - World texture

/// The globe's skin: MapKit imagery of the whole world, reprojected, with the
/// planted seeds painted into it.
///
/// The seeds are drawn into the texture rather than placed as nodes on the
/// sphere on purpose. Marker nodes have to be positioned in `SCNSphere`'s own
/// frame, and any disagreement between that frame and the texture's puts every
/// seed in the sea. Painted in, map and markers are the same pixels and cannot
/// disagree; occlusion and shading come out right for free.
///
/// Held for the process because the tour can be re-entered, and because this is
/// the only part of the closing scene that can be slow.
@MainActor
enum WorldTexture {
    struct Skin {
        /// The map, seeds included.
        var surface: UIImage
        /// The seeds alone on black, used as an emission map so they stay lit
        /// on the night side instead of switching off as the globe turns.
        var glow: UIImage
    }

    private static var cached: Skin?
    private static var inFlight: Task<Skin?, Never>?

    static func load(cities: [CLLocationCoordinate2D]) async -> Skin? {
        if let cached { return cached }
        if let inFlight { return await inFlight.value }

        let task = Task<Skin?, Never> {
            let skin = await build(cities: cities)
            cached = skin
            inFlight = nil
            return skin
        }
        inFlight = task
        return await task.value
    }

    /// The latitude Web Mercator stops at, where the projection runs to infinity.
    private static let mercatorLimit = 85.05112877980659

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

        return await withTaskGroup(of: Tile?.self) { group in
            for rect in rects {
                group.addTask { await tile(of: rect) }
            }
            var tiles: [Tile] = []
            for await tile in group {
                if let tile { tiles.append(tile) }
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

    private static let textureSize = (width: 1024, height: 512)

    private static func build(cities: [CLLocationCoordinate2D]) async -> Skin? {
        let tiles = await worldTiles()
        guard !tiles.isEmpty else { return nil }
        return compose(tiles: tiles, cities: cities)
    }

    /// Mercator to equirectangular, then the seeds on top.
    ///
    /// `SCNSphere` maps its texture with latitude running linearly down the
    /// image; MapKit is Mercator, where latitude runs as `ln(tan(π/4 + φ/2))`.
    /// Wrapped on unchanged the continents stretch toward the poles and every
    /// seed lands north of where it belongs.
    ///
    /// Mercator stops at ±85.05°, so rows past it clamp to the last one — polar
    /// ice smeared over the caps, which is what is there anyway.
    private nonisolated static func compose(tiles: [Tile],
                                            cities: [CLLocationCoordinate2D]) -> Skin? {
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

        guard let mapContext = CGContext(data: &map, width: width, height: height,
                                         bitsPerComponent: 8, bytesPerRow: width * 4,
                                         space: space, bitmapInfo: info),
              let glowContext = CGContext(data: nil, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: space, bitmapInfo: info) else { return nil }
        glowContext.setFillColor(UIColor.black.cgColor)
        glowContext.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let seedGreen = UIColor(red: 0.204, green: 0.780, blue: 0.349, alpha: 1).cgColor
        for city in cities {
            let dot = seedRect(for: city)
            mapContext.setFillColor(seedGreen)
            mapContext.fillEllipse(in: dot)
            mapContext.setStrokeColor(UIColor.white.withAlphaComponent(0.85).cgColor)
            mapContext.setLineWidth(2.5)
            mapContext.strokeEllipse(in: dot)

            glowContext.setFillColor(seedGreen)
            glowContext.fillEllipse(in: dot)
        }

        guard let surface = mapContext.makeImage(),
              let glow = glowContext.makeImage() else { return nil }
        return Skin(surface: UIImage(cgImage: surface), glow: UIImage(cgImage: glow))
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

    /// Where one seed lands in the texture.
    ///
    /// Widened by `1/cos(latitude)`: equirectangular stretches the image
    /// east-west toward the poles, so a round dot here would be squeezed into a
    /// slit by the time it is wrapped back onto the sphere.
    private nonisolated static func seedRect(for city: CLLocationCoordinate2D) -> CGRect {
        let (width, height) = textureSize
        let x = (city.longitude + 180) / 360 * Double(width)
        // CoreGraphics draws from the bottom-left, so south is row 0 here.
        let y = (city.latitude + 90) / 180 * Double(height)
        let radius = 7.0
        let stretch = min(1 / cos(city.latitude * .pi / 180), 3)
        return CGRect(x: x - radius * stretch, y: y - radius,
                      width: radius * 2 * stretch, height: radius * 2)
    }
}

// MARK: - Scene

/// The closing scene: the globe, the sky behind it, and the attribution the
/// snapshot obliges us to show.
struct TourGlobeStage: View {
    var isSpinning: Bool

    var body: some View {
        ZStack {
            starfield
            TourGlobeView(
                cities: TourFixtures.worldCities,
                isSpinning: isSpinning)
                .padding(.bottom, 34)
        }
    }

    /// Space. Generated from a fixed seed so it is the same sky on every run
    /// and never reshuffles on a redraw.
    private var starfield: some View {
        Canvas { context, size in
            var rng = SeededGenerator(seed: 0x5EED_1A11)
            for _ in 0..<150 {
                let x = Double.random(in: 0...size.width, using: &rng)
                let y = Double.random(in: 0...size.height, using: &rng)
                let radius = Double.random(in: 0.3...1.1, using: &rng)
                let alpha = Double.random(in: 0.18...0.85, using: &rng)
                context.fill(
                    Path(ellipseIn: CGRect(x: x - radius, y: y - radius,
                                           width: radius * 2, height: radius * 2)),
                    with: .color(.white.opacity(alpha)))
            }
        }
        .background {
            RadialGradient(
                colors: [Color(red: 0.06, green: 0.08, blue: 0.16),
                         Color(red: 0.01, green: 0.01, blue: 0.04)],
                center: .center, startRadius: 0, endRadius: 380)
        }
    }
}

/// SplitMix64. Small, fast, and — the only property that matters here —
/// identical every launch.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
