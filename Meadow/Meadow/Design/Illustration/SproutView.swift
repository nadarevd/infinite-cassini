import SwiftUI

/// One seed of the weekly allowance, drawn on its mound of soil.
///
/// Planted seeds are sprouts in one of three shapes, so a row of them never
/// looks stamped; an available seed sits unplanted on its mound. Drawn in the
/// design file's 48 × 80 artboard and scaled to whatever frame it is given.
struct SproutView: View {
    enum Kind: CaseIterable {
        case tall, cotyledon, curl
        /// Not yet planted.
        case available
    }

    var kind: Kind

    static let artboard = CGSize(width: 48, height: 80)

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / Self.artboard.width, size.height / Self.artboard.height)
            context.translateBy(x: (size.width - Self.artboard.width * scale) / 2,
                                y: size.height - Self.artboard.height * scale)
            context.scaleBy(x: scale, y: scale)
            Self.draw(kind, in: &context)
        }
        .aspectRatio(Self.artboard, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private typealias P = IllustrationPalette

    /// Draws one sprout into a context already scaled to the 48 × 80 artboard.
    /// Shared so a scene can paint a whole row in a single canvas.
    static func draw(_ kind: Kind, in context: inout GraphicsContext) {
        // Mound and pebbles, common to every kind.
        context.fill(Path(ellipseIn: CGRect(x: 6, y: 68, width: 36, height: 12)), with: .color(P.soil))
        context.fill(Path(ellipseIn: CGRect(x: 12, y: 70, width: 16, height: 4)), with: .color(P.soilHighlight))
        for (x, y, rx, ry) in [(31.0, 75.5, 1.6, 1.0), (13.5, 76, 1.2, 0.8), (36, 73, 0.9, 0.6)] {
            context.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)),
                         with: .color(P.soilHighlight))
        }

        guard let shape = shapes[kind] else {
            // Available: a seed resting on the mound.
            context.fill(Path(ellipseIn: CGRect(x: 20, y: 66, width: 8, height: 6)), with: .color(P.seed))
            return
        }

        context.stroke(SVGPath.path(shape.stem), with: .color(P.stem),
                       style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for leaf in shape.shadedLeaves { context.fill(SVGPath.path(leaf), with: .color(P.leafShade)) }
        for leaf in shape.leaves { context.fill(SVGPath.path(leaf), with: .color(P.leaf)) }
        // Veins and highlights are clipped to the leaves they sit on: drawn
        // freely, a highlight's curve overshoots the leaf's edge and reads as
        // a shine floating beside it.
        var leafSurface = Path()
        for leaf in shape.shadedLeaves + shape.leaves { leafSurface.addPath(SVGPath.path(leaf)) }
        context.drawLayer { detail in
            detail.clip(to: leafSurface)
            for vein in shape.veins {
                detail.stroke(SVGPath.path(vein), with: .color(P.vein.opacity(0.75)),
                              style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            }
            for highlight in shape.highlights {
                detail.fill(SVGPath.path(highlight), with: .color(P.leafHighlight.opacity(0.8)))
            }
        }
        if let bud = shape.bud {
            context.fill(Path(ellipseIn: CGRect(x: bud.x - 3, y: bud.y - 3, width: 6, height: 6)), with: .color(P.leafShade))
            context.fill(Path(ellipseIn: CGRect(x: bud.x - 2, y: bud.y - 2, width: 2, height: 2)), with: .color(P.leafHighlight))
        }
    }

    /// Path data from the design file's Sprout component.
    private struct Shape {
        var stem: String
        var shadedLeaves: [String]
        var leaves: [String]
        var veins: [String]
        var highlights: [String]
        var bud: CGPoint?
    }

    private static let shapes: [Kind: Shape] = [
        .cotyledon: Shape(
            stem: "M24 72 C24 60 23 52 24 41",
            shadedLeaves: ["M24 43 C14 31 4 36 6 44 C9 50 19 49 24 43 Z"],
            leaves: ["M24 41 C32 27 44 30 42 40 C39 47 30 47 24 41 Z"],
            veins: ["M23 43 C17 40 11 40 8 43", "M25 41 C31 35 37 34 40 37"],
            highlights: ["M28 36 C32 30 37 29 40 32 C36 32 32 34 29 37 Z",
                         "M9 41 C11 37 15 36 18 37 C15 38 12 39 10 42 Z"]),
        .tall: Shape(
            stem: "M24 72 C25 56 22 40 24 23",
            shadedLeaves: ["M24 53 C15 46 8 50 9 55 C12 60 20 58 24 53 Z"],
            leaves: ["M24 40 C33 32 41 35 40 42 C38 47 30 47 24 40 Z",
                     "M24 25 C19 15 23 6 30 5 C33 13 30 21 24 25 Z"],
            veins: ["M23 53 C18 52 13 53 11 55", "M25 40 C30 38 35 38 38 41", "M24 24 C25 18 27 11 29 7"],
            highlights: ["M27 37 C31 34 36 34 39 37 C35 36 31 37 28 39 Z",
                         "M25 17 C25 12 27 8 29 6 C28 10 27 14 26 18 Z"]),
        .curl: Shape(
            stem: "M24 72 C24 64 25 58 28 54 C31 50 30 45 26 44",
            shadedLeaves: ["M22 60 C15 56 10 60 12 64 C14 67 20 66 22 60 Z"],
            leaves: ["M27 51 C35 44 43 47 41 54 C38 59 31 58 27 51 Z"],
            veins: ["M28 51 C32 50 36 50 39 53", "M21 60 C18 60 15 61 13 63"],
            highlights: ["M30 48 C34 45 39 46 41 49 C37 48 34 48 31 50 Z"],
            bud: CGPoint(x: 26, y: 44)),
    ]
}
