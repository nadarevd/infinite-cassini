import SwiftUI

/// One grass tuft of the rustle, `Map/Rustle Tuft` (Figma 461:15825), drawn
/// from the design's own paths so every blade can turn about its root.
///
/// Coordinates are the exported Rest frame's (101 × 118, the 64 × 80 tuft at
/// x 19, ground line at y 70). Each blade's pivot is the centre of its pivot
/// frame in the design, which sits on the root.
enum RustleTuftArt {
    static let canvas = CGSize(width: 101, height: 118)
    /// The tuft's own box inside the canvas, and where it meets the ground.
    static let tuft = CGRect(x: 19, y: 0, width: 64, height: 80)
    static let root = CGPoint(x: 51, y: 70)

    typealias P = IllustrationPalette

    /// Parsed once, here: a `Canvas` redraws every frame of a gust.
    struct Piece {
        var path: Path
        var color: Color

        init(_ data: String, _ color: Color) {
            path = SVGPath.path(data)
            self.color = color
        }

        /// An SVG `<ellipse>` with its `rotate(…)` about the centre.
        init(ellipseAt centre: CGPoint, radii: CGSize, degrees: Double = 0, _ color: Color) {
            path = Path(ellipseIn: CGRect(x: -radii.width, y: -radii.height, width: 2 * radii.width, height: 2 * radii.height))
                .applying(CGAffineTransform(rotationAngle: degrees * .pi / 180)
                    .concatenating(CGAffineTransform(translationX: centre.x, y: centre.y)))
            self.color = color
        }
    }

    struct Blade {
        var pieces: [Piece]
        var pivotX: CGFloat
        /// Amplitude against the front layer (board 06, "Amplitude by blade height").
        var amplitude: Double
        /// Back blades, seed stems and the flower lag the front by 40 ms.
        var lag: Double
    }

    private static func blade(_ body: String, _ light: String, color: Color, pivotX: CGFloat,
                              amplitude: Double, lag: Double = 0) -> Blade {
        Blade(pieces: [Piece(body, color), Piece(light, P.leafHighlight)],
              pivotX: pivotX, amplitude: amplitude, lag: lag)
    }

    /// An oat head: five grains leaning alternately ±30°, shrinking upward
    /// by the design's steps, and the awn tip.
    private static func oatHead(first: CGPoint, step: CGPoint, alternate: CGFloat, tip: CGPoint) -> [Piece] {
        (0..<5).map { index in
            let shrink = CGFloat(index) * 0.06
            let centre = CGPoint(x: first.x + step.x * CGFloat(index) + (index.isMultiple(of: 2) ? 0 : alternate),
                                 y: first.y + step.y * CGFloat(index))
            return Piece(ellipseAt: centre, radii: CGSize(width: 1.1 - shrink, height: 1.9 - shrink * 1.25),
                         degrees: index.isMultiple(of: 2) ? 30 : -30, P.seed)
        } + [Piece(ellipseAt: tip, radii: CGSize(width: 0.8, height: 1.5), P.flowerCenter)]
    }

    /// Back to front, as the design stacks them.
    static let blades: [Blade] = [
        blade("M41.5 70C41.15 56.05 37.5 44.58 37 39C40.95 45.82 45.66 57.6 46.5 70H41.5Z",
              "M42.2 68C41.85 56.05 37.96 47.68 36.7 43.96C38.84 48.92 42.94 57.6 43.5 68H42.2Z",
              color: P.vein, pivotX: 44, amplitude: 0.85, lag: 0.04),
        blade("M54.5 70C54.8 54.25 60.25 41.3 63 35C62.4 42.7 60.22 56 59.5 70H54.5Z",
              "M55.2 68C55.5 54.25 60.32 44.8 62.7 40.6C60.68 46.2 56.98 56 56.5 68H55.2Z",
              color: P.vein, pivotX: 57, amplitude: 0.85, lag: 0.04),
        blade("M47.75 70C47.7 58.3 48.13 48.68 49 44C50.7 49.72 52.13 59.6 52.25 70H47.75Z",
              "M48.38 68C48.33 58.3 48.38 51.28 48.7 48.16C48.96 52.32 49.47 59.6 49.55 68H48.38Z",
              color: P.vein, pivotX: 50, amplitude: 0.85, lag: 0.04),
        Blade(pieces: [Piece("M47.2 70C46.95 51.1 43.85 35.56 43 28C45.23 37.24 48.2 53.2 48.8 70H47.2Z", P.grass)]
                + oatHead(first: CGPoint(x: 42.07, y: 28.60), step: CGPoint(x: 0.225, y: 1.887), alternate: 2.0,
                          tip: CGPoint(x: 43, y: 26.5)),
              pivotX: 48, amplitude: 1.12, lag: 0.04),
        Blade(pieces: [Piece("M57.2 70C57.6 53.35 63.6 39.66 66 33C63.68 41.14 59.76 55.2 58.8 70H57.2Z", P.grass)]
                + oatHead(first: CGPoint(x: 64.87, y: 33.59), step: CGPoint(x: -0.4, y: 1.857), alternate: 2.0,
                          tip: CGPoint(x: 66, y: 31.5)),
              pivotX: 58, amplitude: 1.12, lag: 0.04),
        blade("M37.25 70C36.75 59.65 31.13 51.14 30 47C35.15 52.06 41.55 60.8 42.75 70H37.25Z",
              "M38.02 68C37.52 59.65 31.7 53.44 29.7 50.68C32.76 54.36 38.65 60.8 39.45 68H38.02Z",
              color: P.leafShade, pivotX: 40, amplitude: 0.98),
        blade("M58.25 70C58.75 58.3 67.13 48.68 71 44C69.15 49.72 64.95 59.6 63.75 70H58.25Z",
              "M59.02 68C59.52 58.3 67.1 51.28 70.7 48.16C67.36 52.32 61.25 59.6 60.45 68H59.02Z",
              color: P.leafShade, pivotX: 61, amplitude: 0.98),
        blade("M49.5 70C49.6 56.05 52.25 44.58 54 39C54.8 45.82 54.74 57.6 54.5 70H49.5Z",
              "M50.2 68C50.3 56.05 52.44 47.68 53.7 43.96C52.96 48.92 51.66 57.6 51.5 68H50.2Z",
              color: P.leafShade, pivotX: 52, amplitude: 0.98),
        Blade(pieces: [Piece("M53.25 70C53.05 57.4 50.63 47.04 50 42C51.85 48.16 54.27 58.8 54.75 70H53.25Z", P.grass)]
                + ["M50 42C53.39 37.05 46.61 37.05 50 42Z", "M50 42C55.76 43.69 53.66 37.25 50 42Z",
                   "M50 42C50.17 48 55.65 44.01 50 42Z", "M50 42C44.35 44.01 49.83 48 50 42Z",
                   "M50 42C46.34 37.25 44.24 43.69 50 42Z"].map { Piece($0, P.blossom) }
                + [Piece(ellipseAt: CGPoint(x: 50, y: 42), radii: CGSize(width: 1.5, height: 1.5), P.flowerCenter)],
              pivotX: 54, amplitude: 1.0, lag: 0.04),
        blade("M43 70C42.7 60.55 40 52.78 40 49C43.9 53.62 48.28 61.6 49 70H43Z",
              "M43.84 68C43.54 60.55 40.48 54.88 39.7 52.36C41.44 55.72 44.92 61.6 45.4 68H43.84Z",
              color: P.leaf, pivotX: 46, amplitude: 0.75),
        blade("M53 70C53.35 61 59.75 53.6 63 50C62.35 54.4 59.84 62 59 70H53Z",
              "M53.84 68C54.19 61 59.84 55.6 62.7 53.2C60.28 56.4 55.96 62 55.4 68H53.84Z",
              color: P.leaf, pivotX: 56, amplitude: 0.72),
        blade("M46.75 70C46.7 63.25 47.63 57.7 49 55C51.3 58.3 53.13 64 53.25 70H46.75Z",
              "M47.66 68C47.61 63.25 47.98 59.2 48.7 57.4C48.8 59.8 49.27 64 49.35 68H47.66Z",
              color: P.leaf, pivotX: 50, amplitude: 0.6),
        blade("M35.5 70C35 64.15 29.25 59.34 28 57C33 59.86 39.3 64.8 40.5 70H35.5Z",
              "M36.2 68C35.7 64.15 29.8 60.64 27.7 59.08C30.8 61.16 36.7 64.8 37.5 68H36.2Z",
              color: P.leaf, pivotX: 38, amplitude: 0.55),
        blade("M60.5 70C60.95 63.7 68.5 58.52 72 56C70.35 59.08 66.58 64.4 65.5 70H60.5Z",
              "M61.2 68C61.65 63.7 68.48 59.92 71.7 58.24C68.72 60.48 63.22 64.4 62.5 68H61.2Z",
              color: P.leaf, pivotX: 63, amplitude: 0.58)
    ]

    static let contactShadow = Path(ellipseIn: CGRect(x: 36, y: 67.5, width: 30, height: 5))
    static let rootShade = SVGPath.path("M36 70C40 66.5 46 65.5 51 65.5C56 65.5 62 66.5 66 70C59 71.2 43 71.2 36 70Z")

    struct Leaf {
        var body: Path
        var light: Path
        var midrib: Path
        /// Where it turns: the middle of the leaf.
        var centre: CGPoint

        init(body: String, light: String, midrib: String, centre: CGPoint) {
            self.body = SVGPath.path(body)
            self.light = SVGPath.path(light)
            self.midrib = SVGPath.path(midrib)
            self.centre = centre
        }
    }

    /// A, B, C, matching `Rustle.leafFlights`.
    static let leaves: [Leaf] = [
        Leaf(body: "M36.5299 62.3841C33.9143 57.505 36.3897 53.3395 41.6941 52.6716C42.6613 56.9234 40.819 61.1763 36.5299 62.3841Z",
             light: "M36.5299 62.3841C33.9143 57.505 36.3897 53.3395 41.6941 52.6716C39.4527 55.7157 37.673 59.2544 36.5299 62.3841Z",
             midrib: "M37.4179 62.8562C39.6668 59.6916 41.2977 56.1984 42.0657 54.115", centre: CGPoint(x: 38.6, y: 57.5)),
        Leaf(body: "M64.8338 61.75C59.6186 61.7071 57.4735 57.8591 59.5346 53.2695C63.4395 54.367 65.962 57.7433 64.8338 61.75Z",
             light: "M64.8338 61.75C59.6186 61.7071 57.4735 57.8591 59.5346 53.2695C60.8869 56.4338 62.8709 59.439 64.8338 61.75Z",
             midrib: "M65.6496 61.2402C64.2189 58.0071 62.1946 55.1449 60.8803 53.6078", centre: CGPoint(x: 61.8, y: 57.5)),
        Leaf(body: "M47.972 46.6285C48.8457 42.4795 52.215 41.4447 55.4896 43.8923C53.997 46.8087 50.9388 48.2304 47.972 46.6285Z",
             light: "M47.972 46.6285C48.8457 42.4795 52.215 41.4447 55.4896 43.8923C52.7865 44.4185 50.1042 45.4693 47.972 46.6285Z",
             midrib: "M48.2412 47.3681C51.0434 46.8803 53.6061 45.7347 55.007 44.9055", centre: CGPoint(x: 51.7, y: 44.8))
    ]

    // MARK: - Far sprig, `Map/Rustle Tuft · Far` (461:18410), 32 × 33, ground at y 17

    static let farCanvas = CGSize(width: 32, height: 33)
    static let farRoot = CGPoint(x: 15, y: 17)
    /// Back to front; the seed head rides the second blade.
    static let farBlades: [[Piece]] = [
        [Piece("M11.7 17C11.7 11.5 9.48 7.65 10 6C10.65 8.2 14.3 12.6 14.3 17H11.7Z", P.leafShade)],
        [Piece("M15.5 17C15.5 10 17.8 5.1 18 3C18.25 5.8 16.5 11.4 16.5 17H15.5Z", P.grass),
         Piece(ellipseAt: CGPoint(x: 18, y: 3), radii: CGSize(width: 1.2, height: 2), P.seed)],
        [Piece("M13.5 17C13.5 11 14.4 6.8 15 5C15.75 7.4 16.5 12.2 16.5 17H13.5Z", P.leaf)],
        [Piece("M16.7 17C16.7 13 20.48 10.2 21 9C21.65 10.6 19.3 13.8 19.3 17H16.7Z", P.leaf)]
    ]
}

/// Draws one tuft at `time` seconds into a gust (nil: at rest).
struct RustleTuftView: View {
    var zoom: Rustle.Zoom
    /// Seconds into the current gust, or nil while still.
    var time: Double?
    /// A follower sways less than the tuft leading the gust.
    var amplitude: Double = 1
    /// Loose leaves this tuft carries (A, B, C in order).
    var leaves: Int
    var reduceMotion: Bool

    var body: some View {
        let width = zoom.tuftWidth
        if zoom == .far {
            let scale = width / 20
            Canvas { context, _ in
                context.scaleBy(x: scale, y: scale)
                drawFar(&context, angle: reduceMotion ? 0 : Rustle.farAngle(at: time ?? -1) * amplitude)
            }
            .frame(width: RustleTuftArt.farCanvas.width * scale, height: RustleTuftArt.farCanvas.height * scale)
        } else {
            let scale = width / RustleTuftArt.tuft.width
            Canvas { context, _ in
                context.scaleBy(x: scale, y: scale)
                if reduceMotion {
                    // Board 06: a 300 ms cross-fade to Leaves lifting with
                    // leaves at 50%, and back. Nothing moves.
                    let mix = Rustle.reducedMix(at: time ?? -1)
                    var rest = context
                    rest.opacity = 1 - mix
                    draw(&rest, at: nil, leafOpacity: 1)
                    if mix > 0 {
                        var lifting = context
                        lifting.opacity = mix
                        draw(&lifting, at: Rustle.liftingTime, leafOpacity: 0.5)
                    }
                } else {
                    draw(&context, at: time, leafOpacity: 1)
                }
            }
            .frame(width: RustleTuftArt.canvas.width * scale, height: RustleTuftArt.canvas.height * scale)
        }
    }

    private func draw(_ context: inout GraphicsContext, at time: Double?, leafOpacity: Double) {
        let art = RustleTuftArt.self
        context.fill(art.contactShadow, with: .color(IllustrationPalette.groundShadow.opacity(0.32)))
        let span = art.tuft.width
        for blade in art.blades {
            // The gust crosses the tuft left to right in 60 ms.
            let stagger = Double((blade.pivotX - art.tuft.minX) / span) * 0.06
            let degrees = time.map { Rustle.bladeAngle(at: $0, amplitude: blade.amplitude * amplitude, delay: blade.lag + stagger) } ?? 0
            var layer = context
            if degrees != 0 {
                layer.translateBy(x: blade.pivotX, y: art.root.y)
                layer.rotate(by: .degrees(degrees))
                layer.translateBy(x: -blade.pivotX, y: -art.root.y)
            }
            for piece in blade.pieces {
                layer.fill(piece.path, with: .color(piece.color))
            }
        }
        context.fill(art.rootShade, with: .color(IllustrationPalette.vein))
        for (index, leaf) in art.leaves.enumerated() where index < leaves {
            let pose = time.map { Rustle.leafPose(Rustle.leafFlights[index], at: $0) }
                ?? Rustle.LeafPose(opacity: Rustle.leafFlights[index].hiddenAtRest ? 0 : 1)
            guard pose.opacity > 0 else { continue }
            var layer = context
            layer.opacity = pose.opacity * leafOpacity
            let centre = leaf.centre
            layer.translateBy(x: centre.x + pose.offset.width, y: centre.y + pose.offset.height)
            layer.rotate(by: .degrees(pose.degrees))
            layer.translateBy(x: -centre.x, y: -centre.y)
            layer.fill(leaf.body, with: .color(IllustrationPalette.stem))
            layer.fill(leaf.light, with: .color(IllustrationPalette.leaf))
            layer.stroke(leaf.midrib, with: .color(IllustrationPalette.vein), style: StrokeStyle(lineWidth: 0.6, lineCap: .round))
        }
    }

    private func drawFar(_ context: inout GraphicsContext, angle: Double) {
        let root = RustleTuftArt.farRoot
        context.fill(Path(ellipseIn: CGRect(x: 9, y: 16.4, width: 12, height: 2.6)),
                     with: .color(IllustrationPalette.groundShadow.opacity(0.3)))
        for (index, blade) in RustleTuftArt.farBlades.enumerated() {
            var layer = context
            if angle != 0 {
                // Taller blades lean further, the seed head most.
                let amplitude = [0.9, 1.1, 1.0, 0.8][index]
                layer.translateBy(x: root.x, y: root.y)
                layer.rotate(by: .degrees(angle * amplitude))
                layer.translateBy(x: -root.x, y: -root.y)
            }
            for piece in blade { layer.fill(piece.path, with: .color(piece.color)) }
        }
    }
}

#Preview {
    HStack(alignment: .bottom, spacing: 24) {
        RustleTuftView(zoom: .street, time: nil, leaves: 3, reduceMotion: false)
        RustleTuftView(zoom: .street, time: 0.72, leaves: 3, reduceMotion: false)
        RustleTuftView(zoom: .street, time: 1.6, leaves: 3, reduceMotion: false)
        RustleTuftView(zoom: .far, time: nil, leaves: 0, reduceMotion: false)
    }
    .padding()
    .background(Color(red: 0.11, green: 0.15, blue: 0.13))
}
