import Foundation

/// A nameplate's art as data: layers of shapes, paints and animations from a
/// fixed set (docs/nameplates/SCENE-FORMAT.md). The server delivers it in
/// `nameplate_catalog.art`; every plate also ships in the bundle. Nothing in
/// it is executable: the renderer only reads numbers, colours and path data.
struct NameplateScene: Codable, Equatable, Sendable {
    static let formatName = "meadow.nameplate.scene"
    /// The newest format this build draws. A newer scene fails to decode, and
    /// the store falls back to the bundled copy.
    static let supportedVersion = 1

    var format: String
    var version: Int
    var id: String
    var name: String
    /// The plate's dark base colour, behind the art and under the fade.
    var base: String
    /// Nominal loop length in seconds (informational; each animation has its own).
    var loop: Double
    /// The art box, [200, 56].
    var size: [Double]
    var gradients: [String: Gradient]
    var root: Node

    init(format: String = NameplateScene.formatName, version: Int = NameplateScene.supportedVersion,
         id: String, name: String, base: String, loop: Double = 6, size: [Double] = [200, 56],
         gradients: [String: Gradient] = [:], root: Node) {
        self.format = format; self.version = version; self.id = id; self.name = name
        self.base = base; self.loop = loop; self.size = size; self.gradients = gradients; self.root = root
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.decode(String.self, forKey: .format)
        version = try c.decode(Int.self, forKey: .version)
        guard format == Self.formatName else {
            throw DecodingError.dataCorruptedError(forKey: .format, in: c, debugDescription: "not a nameplate scene")
        }
        guard (1...Self.supportedVersion).contains(version) else {
            throw DecodingError.dataCorruptedError(forKey: .version, in: c, debugDescription: "scene version \(version)")
        }
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        base = try c.decode(String.self, forKey: .base)
        loop = try c.decodeIfPresent(Double.self, forKey: .loop) ?? 6
        size = try c.decodeIfPresent([Double].self, forKey: .size) ?? [200, 56]
        gradients = try c.decodeIfPresent([String: Gradient].self, forKey: .gradients) ?? [:]
        root = try c.decode(Node.self, forKey: .root)
    }

    // MARK: - Paint

    enum Paint: Codable, Equatable, Sendable {
        case none
        case color(String)
        case gradient(String)

        private struct Ref: Codable { var gradient: String }

        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) {
                if s == "none" { self = .none; return }
                guard NameplateColor(hex: s) != nil else {
                    throw DecodingError.dataCorruptedError(in: c, debugDescription: "colour \(s)")
                }
                self = .color(s)
            } else {
                self = .gradient(try c.decode(Ref.self).gradient)
            }
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.singleValueContainer()
            switch self {
            case .none: try c.encode("none")
            case .color(let s): try c.encode(s)
            case .gradient(let id): try c.encode(Ref(gradient: id))
            }
        }
    }

    struct Gradient: Codable, Equatable, Sendable {
        enum Kind: String, Codable, Sendable { case linear, radial }
        /// `bbox`: coordinates are fractions of the filled shape's bounds
        /// (SVG objectBoundingBox). `user`: art coordinates.
        enum Units: String, Codable, Sendable { case bbox, user }
        struct Stop: Codable, Equatable, Sendable {
            var o: Double
            var c: String
            var a: Double?
        }
        var type: Kind
        var units: Units
        var x1: Double?, y1: Double?, x2: Double?, y2: Double?
        var cx: Double?, cy: Double?, r: Double?
        var stops: [Stop]
    }

    // MARK: - Nodes

    struct Node: Codable, Equatable, Sendable {
        enum Kind: String, Codable, Sendable { case g, path, rect, circle, ellipse }
        var t: Kind
        var children: [Node]?
        // geometry
        var d: String?
        var x: Double?, y: Double?, w: Double?, h: Double?, rx: Double?, ry: Double?
        var cx: Double?, cy: Double?, r: Double?
        // style (fill, stroke, strokeWidth, lineCap, lineJoin are inherited)
        var fill: Paint?
        var stroke: Paint?
        var strokeWidth: Double?
        var lineCap: String?
        var lineJoin: String?
        var opacity: Double?
        var fillOpacity: Double?
        var strokeOpacity: Double?
        /// SVG matrix [a b c d e f], local to parent.
        var transform: [Double]?
        /// Shapes whose union clips this node, in its local coordinates.
        var clip: [Node]?
        var anim: Animation?

        init(t: Kind, children: [Node]? = nil, d: String? = nil) {
            self.t = t; self.children = children; self.d = d
        }
    }

    // MARK: - Animation

    struct Animation: Codable, Equatable, Sendable {
        enum Kind: String, Codable, Sendable, CaseIterable {
            case drift, fall, twinkle, sway, bob, ripple, rise, flash, blink, pulse, fly
            case shimmer, curtain, flame, rays, cyc, cycs, slide, gust, shoot
            /// A kind this build does not know: the node is drawn still.
            case unknown

            init(from decoder: Decoder) throws {
                let raw = try decoder.singleValueContainer().decode(String.self)
                self = Kind(rawValue: raw) ?? .unknown
            }
        }
        enum Ease: String, Codable, Sendable {
            case linear
            case easeInOut = "ease-in-out"

            init(from decoder: Decoder) throws {
                let raw = try decoder.singleValueContainer().decode(String.self)
                self = Ease(rawValue: raw) ?? .linear
            }
        }
        var kind: Kind
        /// Seconds per cycle.
        var dur: Double
        /// CSS animation-delay in seconds; negative starts mid-cycle.
        var delay: Double
        var ease: Ease
        var params: [String: Double]?
        /// cyc / cycs: four colours.
        var colors: [String]?
        /// transform-origin in the node's local coordinates.
        var origin: [Double]?

        func param(_ name: String, _ fallback: Double) -> Double { params?[name] ?? fallback }
    }
}

/// An sRGB colour with alpha, parsed from "#rgb", "#rrggbb" or "#rrggbbaa".
struct NameplateColor: Equatable, Sendable {
    var r: Double, g: Double, b: Double, a: Double

    init(r: Double, g: Double, b: Double, a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }

    init?(hex: String) {
        guard hex.hasPrefix("#") else { return nil }
        var digits = Array(hex.dropFirst())
        if digits.count == 3 { digits = digits.flatMap { [$0, $0] } }
        guard digits.count == 6 || digits.count == 8,
              let value = UInt64(String(digits), radix: 16) else { return nil }
        if digits.count == 8 {
            r = Double((value >> 24) & 0xff) / 255; g = Double((value >> 16) & 0xff) / 255
            b = Double((value >> 8) & 0xff) / 255; a = Double(value & 0xff) / 255
        } else {
            r = Double((value >> 16) & 0xff) / 255; g = Double((value >> 8) & 0xff) / 255
            b = Double(value & 0xff) / 255; a = 1
        }
    }

    func mixed(with other: NameplateColor, _ t: Double) -> NameplateColor {
        NameplateColor(r: r + (other.r - r) * t, g: g + (other.g - g) * t,
                       b: b + (other.b - b) * t, a: a + (other.a - a) * t)
    }
}
