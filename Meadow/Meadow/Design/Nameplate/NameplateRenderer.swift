import SwiftUI

/// A scene compiled for drawing: paths parsed, gradients resolved, colours
/// converted, once. `draw(in:time:)` then only evaluates animations and
/// issues fills, so a frame allocates next to nothing.
final class NameplateRenderer {
    let scene: NameplateScene
    let base: Color
    private let root: Item

    init(scene: NameplateScene) {
        self.scene = scene
        base = Self.color(NameplateColor(hex: scene.base) ?? NameplateColor(r: 0.08, g: 0.08, b: 0.11))
        let compiler = Compiler(gradients: scene.gradients)
        root = compiler.compile(scene.root, inherited: .initial)
    }

    /// Draws the art in its own coordinates (0...200 x 0...56) at `time`
    /// seconds on the shared clock.
    func draw(in context: inout GraphicsContext, time: Double) {
        let opacity = context.opacity
        draw(root, in: &context, time: time, alpha: opacity, fill: nil, stroke: nil)
        context.opacity = opacity
    }

    // MARK: - Drawing

    private func draw(_ item: Item, in context: inout GraphicsContext, time: Double,
                      alpha: Double, fill: GraphicsContext.Shading?, stroke: GraphicsContext.Shading?) {
        var opacity = item.opacity
        var transform = item.transform
        var fill = fill, stroke = stroke
        if let anim = item.anim {
            let sample = NameplateAnimator.sample(anim, at: time, colors: item.animColors)
            if let o = sample.opacity { opacity = o }
            if let m = sample.transform { transform = m }
            if let c = sample.color {
                if anim.kind == .cycs { stroke = .color(Self.color(c)) } else { fill = .color(Self.color(c)) }
            }
        }
        let a = alpha * opacity
        if a < 0.002 { return }

        let saved = context.transform
        if let transform { context.concatenate(transform) }
        defer { context.transform = saved }

        switch item.content {
        case .shape(let shape):
            drawShape(shape, in: &context, alpha: a, fill: fill, stroke: stroke)
        case .group(let children):
            if let clip = item.clip {
                var clipped = context
                clipped.clip(to: clip)
                drawChildren(children, of: item, in: &clipped, time: time, alpha: a, fill: fill, stroke: stroke)
            } else {
                drawChildren(children, of: item, in: &context, time: time, alpha: a, fill: fill, stroke: stroke)
            }
        }
    }

    private func drawChildren(_ children: [Item], of item: Item, in context: inout GraphicsContext, time: Double,
                              alpha: Double, fill: GraphicsContext.Shading?, stroke: GraphicsContext.Shading?) {
        // Group opacity composites the group as one layer (SVG): overlapping
        // children must not show through each other. Only needed when there
        // is more than one shape to overlap.
        if alpha < 0.998 && item.shapeCount > 1 {
            context.opacity = alpha
            context.drawLayer { layer in
                layer.opacity = 1
                for child in children {
                    draw(child, in: &layer, time: time, alpha: 1, fill: fill, stroke: stroke)
                }
            }
        } else {
            for child in children {
                draw(child, in: &context, time: time, alpha: alpha, fill: fill, stroke: stroke)
            }
        }
    }

    private func drawShape(_ shape: ShapeItem, in context: inout GraphicsContext, alpha: Double,
                           fill: GraphicsContext.Shading?, stroke: GraphicsContext.Shading?) {
        switch shape.fill {
        case .none: break
        case .solid(let shading):
            context.opacity = alpha * shape.fillOpacity
            context.fill(shape.path, with: shading)
        case .inherited:
            if let fill {
                context.opacity = alpha * shape.fillOpacity
                context.fill(shape.path, with: fill)
            }
        case .gradient(let g):
            context.opacity = alpha * shape.fillOpacity
            if let toUser = g.toUser {
                let saved = context.transform
                context.concatenate(toUser)
                context.fill(g.unitPath, with: g.shading)
                context.transform = saved
            } else {
                context.fill(shape.path, with: g.shading)
            }
        }
        guard let style = shape.strokeStyle else { return }
        switch shape.stroke {
        case .none: break
        case .solid(let shading):
            context.opacity = alpha * shape.strokeOpacity
            context.stroke(shape.path, with: shading, style: style)
        case .inherited:
            if let stroke {
                context.opacity = alpha * shape.strokeOpacity
                context.stroke(shape.path, with: stroke, style: style)
            }
        case .gradient(let g):
            context.opacity = alpha * shape.strokeOpacity
            context.stroke(shape.path, with: g.userShading, style: style)
        }
    }

    // MARK: - Compiled form

    fileprivate final class Item {
        enum Content { case group([Item]), shape(ShapeItem) }
        let content: Content
        let opacity: Double
        let transform: CGAffineTransform?
        let clip: Path?
        let anim: NameplateScene.Animation?
        let animColors: [NameplateColor]
        let shapeCount: Int

        init(content: Content, opacity: Double, transform: CGAffineTransform?, clip: Path?,
             anim: NameplateScene.Animation?) {
            self.content = content
            self.opacity = opacity
            self.transform = transform
            self.clip = clip
            self.anim = anim?.kind == .unknown ? nil : anim
            self.animColors = anim.map(NameplateAnimator.colors) ?? []
            switch content {
            case .shape: shapeCount = 1
            case .group(let children): shapeCount = children.reduce(0) { $0 + $1.shapeCount }
            }
        }
    }

    fileprivate struct GradientFill {
        /// Shading in the gradient's own space (unit box for `bbox` units).
        var shading: GraphicsContext.Shading
        /// Unit box to art coordinates, for `bbox` units; nil for `user`.
        var toUser: CGAffineTransform?
        /// The shape in the unit box, so the fill is exact for ellipses.
        var unitPath: Path
        /// The same gradient laid out in art coordinates (strokes).
        var userShading: GraphicsContext.Shading
    }

    fileprivate enum Paint {
        case none
        case inherited
        case solid(GraphicsContext.Shading)
        case gradient(GradientFill)
    }

    fileprivate struct ShapeItem {
        var path: Path
        var fill: Paint
        var stroke: Paint
        var strokeStyle: StrokeStyle?
        var fillOpacity: Double
        var strokeOpacity: Double
    }

    /// Inherited presentation attributes (SVG): fill, stroke, stroke-width,
    /// caps and joins. `fill == nil` means "from an animated ancestor".
    fileprivate struct Inherited {
        var fill: NameplateScene.Paint?
        var stroke: NameplateScene.Paint?
        var strokeWidth: Double
        var lineCap: String?
        var lineJoin: String?

        static let initial = Inherited(fill: .color("#000000"), stroke: NameplateScene.Paint.none, strokeWidth: 1)
    }

    private struct Compiler {
        let gradients: [String: NameplateScene.Gradient]

        func compile(_ node: NameplateScene.Node, inherited parent: Inherited) -> Item {
            var inherited = parent
            if let fill = node.fill { inherited.fill = fill }
            if let stroke = node.stroke { inherited.stroke = stroke }
            if let w = node.strokeWidth { inherited.strokeWidth = w }
            if let c = node.lineCap { inherited.lineCap = c }
            if let j = node.lineJoin { inherited.lineJoin = j }
            // A colour animation on this node overrides its fill (cyc) or
            // stroke (cycs) for everything below that does not set its own.
            if node.anim?.kind == .cyc { inherited.fill = nil }
            if node.anim?.kind == .cycs { inherited.stroke = nil }

            let content: Item.Content
            if node.t == .g {
                content = .group((node.children ?? []).map { compile($0, inherited: inherited) })
            } else {
                content = .shape(shape(node, inherited))
            }
            let clip: Path? = node.clip.map { shapes in
                var union = Path()
                for s in shapes { union.addPath(geometry(s)) }
                return union
            }
            var transform: CGAffineTransform?
            if let m = node.transform, m.count == 6 {
                transform = CGAffineTransform(a: m[0], b: m[1], c: m[2], d: m[3], tx: m[4], ty: m[5])
            }
            return Item(content: content, opacity: node.opacity ?? 1, transform: transform, clip: clip,
                        anim: node.anim)
        }

        private func shape(_ node: NameplateScene.Node, _ inherited: Inherited) -> ShapeItem {
            let path = geometry(node)
            let bounds = path.boundingRect
            let width = inherited.strokeWidth
            var style: StrokeStyle?
            if width > 0 {
                style = StrokeStyle(lineWidth: width, lineCap: Self.cap(inherited.lineCap),
                                    lineJoin: Self.join(inherited.lineJoin), miterLimit: 4)
            }
            return ShapeItem(path: path,
                         fill: paint(inherited.fill, path: path, bounds: bounds),
                         stroke: paint(inherited.stroke, path: path, bounds: bounds),
                         strokeStyle: style,
                         fillOpacity: node.fillOpacity ?? 1,
                         strokeOpacity: node.strokeOpacity ?? 1)
        }

        func geometry(_ node: NameplateScene.Node) -> Path {
            switch node.t {
            case .g:
                var union = Path()
                for child in node.children ?? [] { union.addPath(geometry(child)) }
                return union
            case .path:
                return (try? NameplatePathParser.path(node.d ?? "")) ?? Path()
            case .rect:
                let rect = CGRect(x: node.x ?? 0, y: node.y ?? 0, width: max(0, node.w ?? 0), height: max(0, node.h ?? 0))
                let rx = min(node.rx ?? node.ry ?? 0, rect.width / 2)
                let ry = min(node.ry ?? node.rx ?? 0, rect.height / 2)
                if rx > 0 || ry > 0 {
                    return Path(roundedRect: rect, cornerSize: CGSize(width: rx, height: ry), style: .circular)
                }
                return Path(rect)
            case .circle:
                let r = max(0, node.r ?? 0)
                return Path(ellipseIn: CGRect(x: (node.cx ?? 0) - r, y: (node.cy ?? 0) - r, width: 2 * r, height: 2 * r))
            case .ellipse:
                let rx = max(0, node.rx ?? 0), ry = max(0, node.ry ?? 0)
                return Path(ellipseIn: CGRect(x: (node.cx ?? 0) - rx, y: (node.cy ?? 0) - ry, width: 2 * rx, height: 2 * ry))
            }
        }

        private func paint(_ paint: NameplateScene.Paint?, path: Path, bounds: CGRect) -> Paint {
            guard let paint else { return .inherited }
            switch paint {
            case .none:
                return .none
            case .color(let hex):
                guard let c = NameplateColor(hex: hex) else { return .none }
                return .solid(.color(NameplateRenderer.color(c)))
            case .gradient(let id):
                guard let g = gradients[id], !g.stops.isEmpty else { return .none }
                return gradientFill(g, path: path, bounds: bounds)
            }
        }

        private func gradientFill(_ g: NameplateScene.Gradient, path: Path, bounds: CGRect) -> Paint {
            let stops = g.stops.map { stop -> Gradient.Stop in
                var c = NameplateColor(hex: stop.c) ?? NameplateColor(r: 0, g: 0, b: 0)
                c.a *= stop.a ?? 1
                return Gradient.Stop(color: NameplateRenderer.color(c), location: min(1, max(0, stop.o)))
            }
            let gradient = Gradient(stops: stops)
            func shading(in box: CGRect) -> GraphicsContext.Shading {
                func pt(_ x: Double, _ y: Double) -> CGPoint {
                    CGPoint(x: box.minX + x * box.width, y: box.minY + y * box.height)
                }
                switch g.type {
                case .linear:
                    return .linearGradient(gradient, startPoint: pt(g.x1 ?? 0, g.y1 ?? 0), endPoint: pt(g.x2 ?? 1, g.y2 ?? 0))
                case .radial:
                    return .radialGradient(gradient, center: pt(g.cx ?? 0.5, g.cy ?? 0.5), startRadius: 0,
                                           endRadius: (g.r ?? 0.5) * box.width)
                }
            }
            switch g.units {
            case .user:
                let s = shading(in: CGRect(x: 0, y: 0, width: 1, height: 1))
                return .gradient(GradientFill(shading: s, toUser: nil, unitPath: path, userShading: s))
            case .bbox:
                guard bounds.width > 0, bounds.height > 0 else { return .none }
                let toUser = CGAffineTransform(a: bounds.width, b: 0, c: 0, d: bounds.height,
                                               tx: bounds.minX, ty: bounds.minY)
                return .gradient(GradientFill(shading: shading(in: CGRect(x: 0, y: 0, width: 1, height: 1)),
                                              toUser: toUser,
                                              unitPath: path.applying(toUser.inverted()),
                                              userShading: shading(in: bounds)))
            }
        }

        static func cap(_ s: String?) -> CGLineCap {
            switch s { case "round": return .round; case "square": return .square; default: return .butt }
        }
        static func join(_ s: String?) -> CGLineJoin {
            switch s { case "round": return .round; case "bevel": return .bevel; default: return .miter }
        }
    }

    static func color(_ c: NameplateColor) -> Color {
        Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: c.a)
    }
}
