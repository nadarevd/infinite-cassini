import SwiftUI

/// The edge-to-edge meadow: three hills, grass and flowers, and the week's
/// seeds as a row of sprouts.
///
/// Drawn in the design file's 402 × 280 artboard and scaled to the width it is
/// given. The bottom fades out through a mask rather than into a fixed colour,
/// so it sits on any surface in either appearance.
struct MeadowSceneView: View {
    /// The weekly allowance, one sprout per seed.
    var seedCount: Int
    /// How many of those are already planted. The rest show as seeds.
    var plantedCount: Int

    static let artboard = CGSize(width: 402, height: 280)

    var body: some View {
        Canvas { context, size in
            let scale = size.width / Self.artboard.width
            context.scaleBy(x: scale, y: scale)
            drawLandscape(in: &context)
            drawSeeds(in: &context)
        }
        .aspectRatio(Self.artboard, contentMode: .fit)
        .mask {
            LinearGradient(stops: [.init(color: .black, location: 0),
                                   .init(color: .black, location: 0.7),
                                   .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityElement()
        .accessibilityLabel("\(plantedCount) of \(seedCount) seeds planted")
    }

    private typealias P = IllustrationPalette

    // MARK: - Landscape

    private func drawLandscape(in context: inout GraphicsContext) {
        for (data, color) in [(Self.farHill, P.hillFar), (Self.backHill, P.hillBack), (Self.frontHill, P.hillFront)] {
            context.fill(SVGPath.path(data), with: .color(color))
        }
        for (x, y, s) in Self.tufts { drawTuft(at: CGPoint(x: x, y: y), scale: s, in: &context) }
        for (x, y, r) in Self.flowers { drawFlower(at: CGPoint(x: x, y: y), radius: r, in: &context) }
    }

    private func drawTuft(at point: CGPoint, scale s: CGFloat, in context: inout GraphicsContext) {
        for (dx, height, dir) in [(-3.0, 10.0, -1.0), (0, 14, 1), (3, 9, 1), (1, 11, -1)] {
            let x = point.x + dx * s, y = point.y, h = height * s
            var blade = Path()
            blade.move(to: CGPoint(x: x, y: y))
            blade.addCurve(to: CGPoint(x: x + dir * 6, y: y - h),
                           control1: CGPoint(x: x + dir, y: y - h * 0.5),
                           control2: CGPoint(x: x + dir * 3, y: y - h * 0.85))
            blade.addCurve(to: CGPoint(x: x - dir * 1.6, y: y),
                           control1: CGPoint(x: x + dir * 2.5, y: y - h * 0.75),
                           control2: CGPoint(x: x - dir * 0.5, y: y - h * 0.4))
            blade.closeSubpath()
            context.fill(blade, with: .color(P.grass))
        }
    }

    private func drawFlower(at c: CGPoint, radius r: CGFloat, in context: inout GraphicsContext) {
        var stem = Path()
        stem.move(to: CGPoint(x: c.x, y: c.y + r * 1.6))
        stem.addLine(to: CGPoint(x: c.x, y: c.y + r * 5))
        context.stroke(stem, with: .color(P.grass), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
        for (dx, dy) in [(0.0, -1.0), (1, 0), (0, 1), (-1, 0)] {
            let petal = r * 0.85
            context.fill(Path(ellipseIn: CGRect(x: c.x + dx * r - petal, y: c.y + dy * r - petal,
                                                width: petal * 2, height: petal * 2)),
                         with: .color(P.flower))
        }
        let centre = r * 0.7
        context.fill(Path(ellipseIn: CGRect(x: c.x - centre, y: c.y - centre, width: centre * 2, height: centre * 2)),
                     with: .color(P.flowerCenter))
    }

    // MARK: - Seeds

    /// The row sits on the front hill, tallest in the middle, spread wider the
    /// more seeds there are.
    private func drawSeeds(in context: inout GraphicsContext) {
        let count = max(seedCount, 1)
        let rowWidth = min(max(70 * CGFloat(count) - 20, 150), 350)
        let baseline: CGFloat = 235
        let sizes = (0..<count).map { CGFloat(Self.sizeVariation[$0 % Self.sizeVariation.count]) * 1.4 }
        let widths = sizes.map { SproutView.artboard.width * $0 }
        let gap = count > 1 ? (rowWidth - widths.reduce(0, +)) / CGFloat(count - 1) : 0
        var x = (Self.artboard.width - rowWidth) / 2

        for index in 0..<count {
            let scale = sizes[index]
            var sprout = context
            sprout.translateBy(x: x, y: baseline - SproutView.artboard.height * scale)
            sprout.scaleBy(x: scale, y: scale)
            SproutView.draw(index < plantedCount ? Self.kind(at: index, of: count) : .available, in: &sprout)
            x += widths[index] + gap
        }
    }

    /// Tall in the centre, curls at the ends, cotyledons between, so the row
    /// reads as grown rather than stamped.
    private static func kind(at index: Int, of count: Int) -> SproutView.Kind {
        let distance = abs(index - count / 2)
        switch distance {
        case 0: return .tall
        case _ where index == 0 || index == count - 1: return .curl
        default: return distance.isMultiple(of: 2) ? .curl : .cotyledon
        }
    }

    private static let sizeVariation = [0.92, 1, 1.08, 0.96, 0.9, 1.04, 0.94]

    // MARK: - Artwork (from the design file's Meadow Scene)

    private static let farHill = "M0 150 C 70 118, 150 126, 214 140 C 282 154, 340 124, 402 130 L402 280 L0 280 Z"
    // The two nearer hills were drawn on a 200pt artboard and stretched to
    // 280; their y values are scaled by 1.4 here to match.
    private static let backHill = "M0 165.2 C 90 109.2, 190 126, 250 148.4 C 310 170.8, 360 142.8, 402 151.2 L402 280 L0 280 Z"
    private static let frontHill = "M0 204.4 C 80 170.8, 170 179.2, 232 193.2 C 300 210, 350 187.6, 402 196 L402 280 L0 280 Z"

    private static let tufts: [(CGFloat, CGFloat, CGFloat)] = [
        (22, 214, 1), (58, 248, 1.2), (150, 256, 0.9), (236, 250, 1.1),
        (318, 214, 0.9), (372, 246, 1.2), (104, 222, 0.8), (282, 224, 0.8),
    ]
    private static let flowers: [(CGFloat, CGFloat, CGFloat)] = [
        (36, 236, 2.6), (88, 256, 2.2), (206, 262, 2.4), (344, 232, 2.6), (388, 262, 2),
    ]
}
