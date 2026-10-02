import SwiftUI

/// The garden's empty-state illustration, in the design file's 402 × 220
/// artboard, scaled to the width it is given.
///
/// Cropped tight, with no empty sky, so the subject reads at phone size.
/// Planted: five unplanted seeds on their mounds, the middle one cracking
/// open. Collected: a footpath to someone else's sprout, ringed as the place to
/// walk to. Fades out at the bottom through a mask, so it sits on any surface.
struct EmptyGardenSceneView: View {
    enum Mode { case planted, collected }

    var mode: Mode

    static let artboard = CGSize(width: 402, height: 220)

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / Self.artboard.width, y: size.width / Self.artboard.width)
            drawHills(in: &context)
            switch mode {
            case .planted: drawSeeds(in: &context)
            case .collected: drawPathToSprout(in: &context)
            }
        }
        .aspectRatio(Self.artboard, contentMode: .fit)
        .mask {
            LinearGradient(stops: [.init(color: .black, location: 0),
                                   .init(color: .black, location: 0.78),
                                   .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }

    private typealias P = IllustrationPalette
    private typealias S = IllustrationShapes

    private func drawHills(in context: inout GraphicsContext) {
        context.fill(SVGPath.path("M0 70 C 90 40, 200 52, 270 66 C 330 78, 370 58, 402 62 L402 220 L0 220 Z"), with: .color(P.hillFar))
        context.fill(SVGPath.path("M0 98 C 110 62, 230 74, 300 94 C 350 108, 380 92, 402 96 L402 220 L0 220 Z"), with: .color(P.hillBack))
        context.fill(SVGPath.path("M0 140 C 90 112, 190 120, 262 132 C 320 142, 370 126, 402 132 L402 220 L0 220 Z"), with: .color(P.hillFront))
    }

    // MARK: - Planted

    private static let seedColumns: [CGFloat] = [62, 132, 201, 270, 340]

    private func drawSeeds(in context: inout GraphicsContext) {
        for x in Self.seedColumns {
            context.fill(S.ellipse(x, 170, 27, 8.5), with: .color(P.soil))
            context.fill(S.ellipse(x - 6, 167, 12, 2.6), with: .color(P.soilHighlight))
            context.fill(S.ellipse(x + 15, 173, 1.8, 1.1), with: .color(P.soilHighlight))
        }
        for (index, x) in Self.seedColumns.enumerated() {
            let sprouting = index == Self.seedColumns.count / 2
            if sprouting { drawShoot(at: x, in: &context) }
            drawSeed(at: x, cracked: sprouting, in: &context)
        }
        context.fill(S.tuft(at: CGPoint(x: 26, y: 196), scale: 1.1), with: .color(P.grass))
        context.fill(S.tuft(at: CGPoint(x: 378, y: 192), scale: 1), with: .color(P.grass))
    }

    private func drawSeed(at x: CGFloat, cracked: Bool, in context: inout GraphicsContext) {
        var seed = context
        seed.translateBy(x: x, y: 162)
        seed.rotate(by: .degrees(-18))
        seed.fill(S.ellipse(0, 0, 12.5, 8.5), with: .color(P.seed))
        seed.stroke(SVGPath.path("M-10 1.2 C -3 -1 3 -1 10 1.2"), with: .color(P.soil.opacity(0.4)),
                    style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        seed.fill(S.ellipse(-3.5, -3.6, 5, 2), with: .color(P.flower.opacity(0.55)))
        if cracked {
            seed.stroke(SVGPath.path("M2 -7 L 0 -3 L 3 -1"), with: .color(P.soil.opacity(0.6)),
                        style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
        }
    }

    private func drawShoot(at x: CGFloat, in context: inout GraphicsContext) {
        var shoot = context
        shoot.translateBy(x: x - 201, y: 0) // the shoot is drawn for the middle column
        shoot.stroke(SVGPath.path("M203 156 C 203 150, 202 146, 203 140"), with: .color(P.stem),
                     style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        shoot.fill(SVGPath.path("M203 141 C 196 134, 189 137, 190 142 C 192 146, 198 145, 203 141 Z"), with: .color(P.leafShade))
        shoot.fill(SVGPath.path("M203 140 C 209 131, 217 134, 216 140 C 214 145, 208 144, 203 140 Z"), with: .color(P.leaf))
    }

    // MARK: - Collected

    private func drawPathToSprout(in context: inout GraphicsContext) {
        context.stroke(SVGPath.path("M58 226 C 92 196, 150 180, 200 166 C 240 154, 262 142, 276 128"),
                       with: .color(P.soilHighlight),
                       style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [3, 13]))
        context.stroke(S.ellipse(290, 127, 38, 9), with: .color(P.leafHighlight.opacity(0.7)),
                       style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
        context.fill(S.tuft(at: CGPoint(x: 30, y: 198), scale: 1.1), with: .color(P.grass))
        context.fill(S.tuft(at: CGPoint(x: 366, y: 186), scale: 1), with: .color(P.grass))

        // The library's Sprout growth stage (120 × 160), placed as in the design.
        var sprout = context
        sprout.translateBy(x: 233, y: -12.88)
        sprout.scaleBy(x: 0.95, y: 0.95)
        drawSproutStage(in: &sprout)
    }

    private func drawSproutStage(in context: inout GraphicsContext) {
        context.fill(S.ellipse(60, 148, 40, 9), with: .color(P.soil))
        context.fill(S.ellipse(53, 145, 18, 3), with: .color(P.soilHighlight))
        for (x, y, rx, ry) in [(78.0, 151.0, 2.2, 1.3), (36, 150, 1.6, 1), (86, 146, 1.2, 0.8)] {
            context.fill(S.ellipse(x, y, rx, ry), with: .color(P.soilHighlight))
        }
        context.stroke(SVGPath.path("M60 146 C60 132 59 122 60 108"), with: .color(P.stem),
                       style: StrokeStyle(lineWidth: 3.2, lineCap: .round))

        let shaded = SVGPath.path("M60 110 C46 92 32 100 34 112 C38 120 52 118 60 110 Z")
        let lit = SVGPath.path("M60 108 C72 86 90 92 86 106 C82 116 70 116 60 108 Z")
        context.fill(shaded, with: .color(P.leafShade))
        context.fill(lit, with: .color(P.leaf))

        // Veins and highlights stay on their leaves.
        var leaves = Path()
        leaves.addPath(shaded)
        leaves.addPath(lit)
        context.drawLayer { detail in
            detail.clip(to: leaves)
            for vein in ["M59 110 C50 105 42 105 37 110", "M61 107 C69 100 77 98 83 101"] {
                detail.stroke(SVGPath.path(vein), with: .color(P.vein.opacity(0.7)),
                              style: StrokeStyle(lineWidth: 1, lineCap: .round))
            }
            detail.fill(SVGPath.path("M38 104 C41 98 47 96 52 97 C47 99 42 101 39 106 Z"),
                        with: .color(P.leafHighlight.opacity(0.7)))
            detail.fill(SVGPath.path("M67 96 C73 89 81 88 86 92 C80 91 74 93 69 98 Z"),
                        with: .color(P.leafHighlight.opacity(0.8)))
        }
    }
}
