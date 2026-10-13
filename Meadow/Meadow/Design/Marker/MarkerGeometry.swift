import SwiftUI

/// The marker's one coordinate system: points in the 48 × 66 box, origin top
/// left (Figma `Meadow/Markers` · 01). Every layer and state reads from here.
enum MarkerGeometry {
    static let size = CGSize(width: 48, height: 66)
    /// The map coordinate sits on the terminal centre.
    static let anchor = CGPoint(x: 24, y: 62)
    static var anchorUnit: UnitPoint { UnitPoint(x: anchor.x / size.width, y: anchor.y / size.height) }
    /// How far drawing reaches past the box, padded onto map annotations so
    /// nothing is clipped: Eldertree's canopy (61 × 77 pt) to the left and
    /// top, and the lifecycle soil ring's 40 × 13 pt ellipse under the terminal.
    static let mapOverhang = EdgeInsets(top: 12, leading: 14, bottom: 4, trailing: 0)
    /// `anchorUnit` for an annotation padded by `mapOverhang`.
    static var mapAnchorUnit: UnitPoint {
        let pad = mapOverhang
        return UnitPoint(x: (anchor.x + pad.leading) / (size.width + pad.leading + pad.trailing),
                         y: (anchor.y + pad.top) / (size.height + pad.top + pad.bottom))
    }

    static let bodyCentre = CGPoint(x: 24, y: 24)
    static let bodyRadius: CGFloat = 24
    static let bodyRect = CGRect(x: 0, y: 0, width: 48, height: 48)
    /// The rounded-square body: 44 × 44 at (2, 2), corner 13.
    static let squareBody = CGRect(x: 2, y: 2, width: 44, height: 44)
    static let squareCorner: CGFloat = 13

    /// Artwork inside the ring, which is 4 pt on every skin.
    static let circleArtwork = CGRect(x: 4, y: 4, width: 40, height: 40)
    static let squareArtwork = CGRect(x: 6, y: 6, width: 36, height: 36)
    static let squareArtworkCorner: CGFloat = 9

    static func artworkRect(_ shape: MarkerShape) -> CGRect {
        shape == .circle ? circleArtwork : squareArtwork
    }

    static let terminalRadius: CGFloat = 4
    static let neckY: CGFloat = 55
    static let neckHalfWidth: CGFloat = 2

    /// Selection grows the body from 48 to 56 pt about the anchor.
    static let selectedScale: CGFloat = 56 / 48

    /// Badge slots, Ø16: A at 45° top right, B 5° below 3 o'clock.
    static let badgeSize: CGFloat = 16
    static let badgeSlots = [CGPoint(x: 40.97, y: 7.03), CGPoint(x: 47.9, y: 26.1)]
    /// The curator glyph, Ø12, centred on the ring (radius 22) at 200°.
    static let curatorMarkSize: CGFloat = 12
    static let curatorMarkCentre = point(onCircleOf: 22, degrees: 200)

    /// A point on a circle about the body centre; 0° is 3 o'clock, angles grow clockwise.
    static func point(onCircleOf radius: CGFloat, degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: bodyCentre.x + radius * cos(radians), y: bodyCentre.y + radius * sin(radians))
    }

    /// Where the taper leaves the body, and its handle, for one side.
    struct TaperStart: Equatable {
        var point: CGPoint
        var handle: CGPoint
    }

    /// The circle leaves at 130° and 50° (50° either side of 6 o'clock as Figma
    /// draws it: (8.57, 42.39) and (39.43, 42.39)), with a 7.5 pt handle along
    /// the tangent. The square leaves its bottom corner arcs at 70° and 110°
    /// with a 6 pt handle.
    static func taperStart(_ shape: MarkerShape, right: Bool) -> TaperStart {
        let arc = shape == .circle
            ? TaperArc(centre: bodyCentre, radius: bodyRadius, degrees: right ? 50 : 130, handle: 7.5)
            : TaperArc(centre: CGPoint(x: right ? 33 : 15, y: 33), radius: squareCorner,
                       degrees: right ? 70 : 110, handle: 6)
        let radians = arc.degrees * .pi / 180
        let point = CGPoint(x: arc.centre.x + arc.radius * cos(radians), y: arc.centre.y + arc.radius * sin(radians))
        // Tangent pointing down the taper, toward the neck.
        let sign: CGFloat = right ? 1 : -1
        let tangent = CGPoint(x: -sin(radians) * sign, y: cos(radians) * sign)
        return TaperStart(point: point,
                          handle: CGPoint(x: point.x + tangent.x * arc.handle, y: point.y + tangent.y * arc.handle))
    }

    private struct TaperArc {
        var centre: CGPoint
        var radius: CGFloat
        var degrees: Double
        var handle: CGFloat
    }

    /// The silhouette as one closed contour: body arcs, two taper cubics, two
    /// S-curves into the terminal, and the terminal arc. No booleans, no stem.
    static func silhouette(_ shape: MarkerShape) -> Path {
        var path = Path()
        let left = taperStart(shape, right: false)
        let right = taperStart(shape, right: true)
        path.move(to: left.point)
        addBody(shape, to: &path)
        // Right taper to the neck, then the S-curve to the terminal at 45°.
        let neckRight = CGPoint(x: anchor.x + neckHalfWidth, y: neckY)
        path.addCurve(to: neckRight, control1: right.handle,
                      control2: CGPoint(x: neckRight.x, y: neckY - 4.5))
        let joinRight = point(onTerminalAt: -45)
        path.addCurve(to: joinRight, control1: CGPoint(x: neckRight.x, y: 56.6),
                      control2: CGPoint(x: 25.841, y: 58.18))
        // `clockwise: false` is clockwise on screen: SwiftUI's flag reads y up.
        path.addArc(center: anchor, radius: terminalRadius,
                    startAngle: .degrees(-45), endAngle: .degrees(225), clockwise: false)
        let neckLeft = CGPoint(x: anchor.x - neckHalfWidth, y: neckY)
        path.addCurve(to: neckLeft, control1: CGPoint(x: 22.159, y: 58.18),
                      control2: CGPoint(x: neckLeft.x, y: 56.6))
        path.addCurve(to: left.point, control1: CGPoint(x: neckLeft.x, y: neckY - 4.5),
                      control2: left.handle)
        path.closeSubpath()
        return path
    }

    static func point(onTerminalAt degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: anchor.x + terminalRadius * cos(radians), y: anchor.y + terminalRadius * sin(radians))
    }

    private static func addBody(_ shape: MarkerShape, to path: inout Path) {
        switch shape {
        case .circle:
            path.addArc(center: bodyCentre, radius: bodyRadius,
                        startAngle: .degrees(130), endAngle: .degrees(50), clockwise: false)
        case .square:
            let rect = squareBody, radius = squareCorner
            path.addArc(center: CGPoint(x: rect.minX + radius, y: rect.maxY - radius), radius: radius,
                        startAngle: .degrees(110), endAngle: .degrees(180), clockwise: false)
            path.addArc(center: CGPoint(x: rect.minX + radius, y: rect.minY + radius), radius: radius,
                        startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            path.addArc(center: CGPoint(x: rect.maxX - radius, y: rect.minY + radius), radius: radius,
                        startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)
            path.addArc(center: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius), radius: radius,
                        startAngle: .degrees(0), endAngle: .degrees(70), clockwise: false)
        }
    }
}

/// The marker silhouette as a `Shape`, drawn in the 48 × 66 box and scaled to
/// whatever frame it is given. Chassis, specular edge and hairline all use it.
struct MarkerSilhouette: Shape {
    var shape: MarkerShape

    func path(in rect: CGRect) -> Path {
        MarkerGeometry.silhouette(shape).applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY)
                .scaledBy(x: rect.width / MarkerGeometry.size.width,
                          y: rect.height / MarkerGeometry.size.height))
    }
}
