import SwiftUI

/// The skin's static layers on the silhouette: chassis fills and inner
/// shadows, grain, specular edge, outer hairline and drop shadows. Built from
/// the definition alone, so a new skin is data, never a new view.
///
/// Drawn once per skin, shape and screen scale into a bitmap (`MarkerChassisCache`)
/// and shown as an image: dozens of markers on a map cost one texture each, not a
/// gradient stack each.
struct MarkerChassisArt: View {
    var skin: MarkerSkinDefinition
    var shape: MarkerShape

    private var silhouette: MarkerSilhouette { MarkerSilhouette(shape: shape) }
    private var chassis: MarkerSkinDefinition.Chassis { skin.chassis(for: shape) }

    var body: some View {
        ZStack {
            silhouette.fill(baseStyle)
            ForEach(Array(chassis.fills.dropFirst().enumerated()), id: \.offset) { _, paint in
                MarkerPaintLayer(paint: paint).clipShape(silhouette)
            }
            if let grain = chassis.grain {
                MarkerGrain(opacity: grain).clipShape(silhouette)
            }
            if let specular = skin.edge.specular {
                // Inside stroke: twice the width, clipped to the path.
                silhouette.stroke(specular.style, lineWidth: skin.edge.specularWidth * 2)
                    .clipShape(silhouette)
            }
            if let hairline = skin.edge.hairline {
                silhouette.stroke(Color.black.opacity(hairline), lineWidth: 0.5)
            }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height)
        .compositingGroup()
        .modifier(DropShadows(shadows: chassis.dropShadows))
    }

    /// The first fill carries the inner shadows, so they sit under any
    /// translucent sheen or vignette above it, as in Figma.
    private var baseStyle: AnyShapeStyle {
        guard let base = chassis.fills.first else { return AnyShapeStyle(Color.clear) }
        return chassis.innerShadows.reduce(base.style) { style, shadow in
            AnyShapeStyle(style.shadow(.inner(color: Color(markerHex: shadow.color),
                                              radius: shadow.blur / 2, x: shadow.offsetX, y: shadow.offsetY)))
        }
    }
}

/// One fill layer filling the 48 × 66 box. Radial fills are elliptical in
/// Figma (Ø60 × 68 about (24, 22)), which no SwiftUI gradient takes directly,
/// so they draw in a frame of their own proportions.
private struct MarkerPaintLayer: View {
    var paint: MarkerPaint

    var body: some View {
        if paint.kind == .radial, let centre = paint.from, let radius = paint.radius {
            // Three times the ellipse, so the outer stop covers the whole box.
            // Fractions are of the frame (0.5 is its edge), so the ellipse ends at 1/6.
            EllipticalGradient(stops: paint.gradientStops, center: .center,
                               startRadiusFraction: 0, endRadiusFraction: 1.0 / 6)
                .frame(width: radius.horizontal * 6, height: radius.vertical * 6)
                .position(x: centre.horizontal, y: centre.vertical)
                .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height)
        } else {
            Rectangle().fill(paint.style)
        }
    }
}

/// Fine monotone grain, the same every time (a fixed seed), so the cache
/// key needs nothing more than the skin.
private struct MarkerGrain: View {
    var opacity: Double

    var body: some View {
        Canvas { context, size in
            var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
            // Figma: monotone noise, size 0.25, density 0.5.
            for _ in 0..<Int(size.width * size.height * 8) {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let left = Double(seed >> 40 & 0xFFFF) / 65_535 * size.width
                let top = Double(seed >> 20 & 0xFFFF) / 65_535 * size.height
                context.fill(Path(CGRect(x: left, y: top, width: 0.25, height: 0.25)),
                             with: .color(.black.opacity(opacity)))
            }
        }
    }
}

private struct DropShadows: ViewModifier {
    var shadows: [MarkerShadow]

    func body(content: Content) -> some View {
        shadows.reduce(AnyView(content)) { view, shadow in
            AnyView(view.shadow(color: Color(markerHex: shadow.color), radius: shadow.blur / 2,
                                x: shadow.offsetX, y: shadow.offsetY))
        }
    }
}

/// Live layer under the cached art for glass skins: it has to see the map.
struct MarkerBackdrop: View {
    var backdrop: MarkerSkinDefinition.Backdrop
    var shape: MarkerShape

    var body: some View {
        let silhouette = MarkerSilhouette(shape: shape)
        switch backdrop {
        case .liquidGlass:
            Color.clear.glassEffect(.clear, in: silhouette)
        case .frosted:
            silhouette.fill(.ultraThinMaterial)
        }
    }
}

/// Rendered chassis bitmaps, one per skin, shape and screen scale.
///
/// Rendered at the selected size (56 pt), so a selected marker stays sharp
/// and an unselected one is a clean downscale.
@MainActor
enum MarkerChassisCache {
    /// Room around the box for the drop shadows.
    static let padding: CGFloat = 14
    private static var images: [Key: UIImage] = [:]
    private static var rims: [RimKey: UIImage] = [:]

    private struct RimKey: Hashable {
        var shape: MarkerShape
        var scale: CGFloat
    }

    static func rim(for shape: MarkerShape, scale: CGFloat) -> UIImage? {
        let key = RimKey(shape: shape, scale: scale)
        if let image = rims[key] { return image }
        let renderer = ImageRenderer(content: MarkerArtworkRim(shape: shape))
        renderer.scale = scale * MarkerGeometry.selectedScale
        let image = renderer.uiImage
        rims[key] = image
        return image
    }

    private struct Key: Hashable {
        var skin: MarkerSkin
        var shape: MarkerShape
        var scale: CGFloat
    }

    static func image(for skin: MarkerSkinDefinition, shape: MarkerShape, scale: CGFloat) -> UIImage? {
        let key = Key(skin: skin.id, shape: shape, scale: scale)
        if let image = images[key] { return image }
        let renderer = ImageRenderer(content: MarkerChassisArt(skin: skin, shape: shape).padding(padding))
        renderer.scale = scale * MarkerGeometry.selectedScale
        let image = renderer.uiImage
        images[key] = image
        return image
    }
}

/// The cached chassis, laid out in the marker box.
struct MarkerChassisView: View {
    var skin: MarkerSkinDefinition
    var shape: MarkerShape
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack {
            if let backdrop = skin.chassis(for: shape).backdrop {
                MarkerBackdrop(backdrop: backdrop, shape: shape)
            }
            if let image = MarkerChassisCache.image(for: skin, shape: shape, scale: displayScale) {
                Image(uiImage: image).resizable().padding(-MarkerChassisCache.padding)
            }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height)
    }
}

extension MarkerPaint {
    var gradientStops: [Gradient.Stop] {
        stops.map { Gradient.Stop(color: Color(markerHex: $0.color), location: $0.location) }
    }

    /// The paint as a shape style over the 48 × 66 box. Radial paints are
    /// drawn by `MarkerPaintLayer`; as a plain style they fall back to their
    /// first stop.
    var style: AnyShapeStyle {
        let size = MarkerGeometry.size
        func unit(_ point: MarkerPoint?) -> UnitPoint {
            UnitPoint(x: (point?.horizontal ?? size.width / 2) / size.width, y: (point?.vertical ?? 0) / size.height)
        }
        switch kind {
        case .linear:
            return AnyShapeStyle(LinearGradient(stops: gradientStops, startPoint: unit(from), endPoint: unit(end)))
        case .angular:
            return AnyShapeStyle(AngularGradient(stops: gradientStops, center: unit(from), angle: .zero))
        case .solid, .radial:
            return AnyShapeStyle(Color(markerHex: stops.first?.color ?? "#00000000"))
        }
    }
}

extension Color {
    /// `#RRGGBB` or `#RRGGBBAA`, as the skin catalogue writes colours.
    /// Anything else is clear: a bad colour in a skin must not crash the map.
    init(markerHex hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6 || digits.count == 8, let value = UInt64(digits, radix: 16) else {
            self = .clear
            return
        }
        let rgba = digits.count == 6 ? value << 8 | 0xFF : value
        self.init(.sRGB,
                  red: Double(rgba >> 24 & 0xFF) / 255, green: Double(rgba >> 16 & 0xFF) / 255,
                  blue: Double(rgba >> 8 & 0xFF) / 255, opacity: Double(rgba & 0xFF) / 255)
    }
}
