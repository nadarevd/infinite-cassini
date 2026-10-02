import SwiftUI

/// Small shapes shared by the illustrations, from the design file's library.
enum IllustrationShapes {
    /// A tuft of four grass blades rooted at `point`. Fill with
    /// `IllustrationPalette.grass`. `scale` sets the blades' height and spread,
    /// not their width, as in the design file.
    static func tuft(at point: CGPoint, scale s: CGFloat) -> Path {
        var tuft = Path()
        for (dx, height, dir) in [(-3.0, 10.0, -1.0), (0, 14, 1), (3, 9, 1), (1, 11, -1)] {
            let x = point.x + dx * s, y = point.y, h = height * s
            tuft.move(to: CGPoint(x: x, y: y))
            tuft.addCurve(to: CGPoint(x: x + dir * 6, y: y - h),
                          control1: CGPoint(x: x + dir, y: y - h * 0.5),
                          control2: CGPoint(x: x + dir * 3, y: y - h * 0.85))
            tuft.addCurve(to: CGPoint(x: x - dir * 1.6, y: y),
                          control1: CGPoint(x: x + dir * 2.5, y: y - h * 0.75),
                          control2: CGPoint(x: x - dir * 0.5, y: y - h * 0.4))
            tuft.closeSubpath()
        }
        return tuft
    }

    /// An ellipse by centre and radii, as the SVG source describes them.
    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }
}
