import CoreGraphics
import SwiftUI

/// SVG path data (`d`) to a SwiftUI `Path`: M L H V C S Q T A Z, absolute and
/// relative, implicit repeats, packed numbers ("1.5.5", "-1-2") and packed
/// arc flags. Arcs become cubic Béziers.
enum NameplatePathParser {
    struct ParseError: Error, Equatable, CustomStringConvertible {
        var description: String
    }

    /// Absolute segments, as the parser resolves them.
    enum Segment: Equatable {
        case move(CGPoint)
        case line(CGPoint)
        case quad(CGPoint, to: CGPoint)
        case cubic(CGPoint, CGPoint, to: CGPoint)
        case close
    }

    static func path(_ data: String) throws -> Path {
        var path = Path()
        for segment in try segments(data) {
            switch segment {
            case .move(let p): path.move(to: p)
            case .line(let p): path.addLine(to: p)
            case .quad(let c, let p): path.addQuadCurve(to: p, control: c)
            case .cubic(let c1, let c2, let p): path.addCurve(to: p, control1: c1, control2: c2)
            case .close: path.closeSubpath()
            }
        }
        return path
    }

    static func segments(_ data: String) throws -> [Segment] {
        var scanner = Scanner(bytes: Array(data.utf8))
        var out: [Segment] = []
        var command: UInt8 = 0
        var current = CGPoint.zero, start = CGPoint.zero
        var lastCubic: CGPoint?, lastQuad: CGPoint?

        while true {
            scanner.skipSeparators()
            guard let byte = scanner.peek() else { break }
            if Scanner.isCommand(byte) {
                command = byte
                scanner.index += 1
            } else if command == 0 {
                throw ParseError(description: "path must start with a command")
            }
            let relative = command >= 0x61 // lowercase
            let upper = relative ? command - 0x20 : command
            let origin = relative ? current : .zero
            func point() throws -> CGPoint {
                let x = try scanner.number(), y = try scanner.number()
                return CGPoint(x: origin.x + x, y: origin.y + y)
            }

            switch upper {
            case UInt8(ascii: "Z"):
                out.append(.close)
                current = start
                lastCubic = nil; lastQuad = nil
            case UInt8(ascii: "M"):
                current = try point(); start = current
                out.append(.move(current))
                command = relative ? UInt8(ascii: "l") : UInt8(ascii: "L")
                lastCubic = nil; lastQuad = nil
            case UInt8(ascii: "L"):
                current = try point()
                out.append(.line(current))
                lastCubic = nil; lastQuad = nil
            case UInt8(ascii: "H"):
                current = CGPoint(x: origin.x + (try scanner.number()), y: current.y)
                out.append(.line(current))
                lastCubic = nil; lastQuad = nil
            case UInt8(ascii: "V"):
                current = CGPoint(x: current.x, y: (relative ? current.y : 0) + (try scanner.number()))
                out.append(.line(current))
                lastCubic = nil; lastQuad = nil
            case UInt8(ascii: "C"), UInt8(ascii: "S"):
                let c1: CGPoint
                if upper == UInt8(ascii: "C") {
                    c1 = try point()
                } else if let lastCubic {
                    c1 = CGPoint(x: 2 * current.x - lastCubic.x, y: 2 * current.y - lastCubic.y)
                } else {
                    c1 = current
                }
                let c2 = try point(), end = try point()
                out.append(.cubic(c1, c2, to: end))
                lastCubic = c2; lastQuad = nil
                current = end
            case UInt8(ascii: "Q"), UInt8(ascii: "T"):
                let c: CGPoint
                if upper == UInt8(ascii: "Q") {
                    c = try point()
                } else if let lastQuad {
                    c = CGPoint(x: 2 * current.x - lastQuad.x, y: 2 * current.y - lastQuad.y)
                } else {
                    c = current
                }
                let end = try point()
                out.append(.quad(c, to: end))
                lastQuad = c; lastCubic = nil
                current = end
            case UInt8(ascii: "A"):
                let rx = try scanner.number(), ry = try scanner.number(), rotation = try scanner.number()
                let large = try scanner.flag(), sweep = try scanner.flag()
                let end = try point()
                out.append(contentsOf: arc(from: current, to: end, rx: rx, ry: ry,
                                           rotation: rotation, large: large, sweep: sweep))
                lastCubic = nil; lastQuad = nil
                current = end
            default:
                throw ParseError(description: "unknown command \(Character(UnicodeScalar(command)))")
            }
        }
        return out
    }

    /// SVG endpoint arc to cubic Béziers of at most 90 degrees each
    /// (SVG 1.1 implementation notes F.6).
    static func arc(from p1: CGPoint, to p2: CGPoint, rx rxIn: Double, ry ryIn: Double,
                    rotation: Double, large: Bool, sweep: Bool) -> [Segment] {
        if p1 == p2 { return [] }
        var rx = abs(rxIn), ry = abs(ryIn)
        if rx == 0 || ry == 0 { return [.line(p2)] }
        let phi = rotation * .pi / 180, cosPhi = cos(phi), sinPhi = sin(phi)
        let dx = (p1.x - p2.x) / 2, dy = (p1.y - p2.y) / 2
        let x1p = cosPhi * dx + sinPhi * dy, y1p = -sinPhi * dx + cosPhi * dy
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 { rx *= lambda.squareRoot(); ry *= lambda.squareRoot() }
        let numerator = max(0, rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p)
        let denominator = rx * rx * y1p * y1p + ry * ry * x1p * x1p
        var coefficient = denominator == 0 ? 0 : (numerator / denominator).squareRoot()
        if large == sweep { coefficient = -coefficient }
        let cxp = coefficient * rx * y1p / ry, cyp = -coefficient * ry * x1p / rx
        let cx = cosPhi * cxp - sinPhi * cyp + (p1.x + p2.x) / 2
        let cy = sinPhi * cxp + cosPhi * cyp + (p1.y + p2.y) / 2
        func angle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var delta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && delta > 0 { delta -= 2 * .pi }
        if sweep && delta < 0 { delta += 2 * .pi }

        let count = max(1, Int((abs(delta) / (.pi / 2)).rounded(.up)))
        let step = delta / Double(count)
        let k = 4.0 / 3.0 * tan(step / 4)
        func onEllipse(_ t: Double) -> (CGPoint, CGPoint) { // point, derivative
            let x = rx * cos(t), y = ry * sin(t)
            let dxdt = -rx * sin(t), dydt = ry * cos(t)
            return (CGPoint(x: cosPhi * x - sinPhi * y + cx, y: sinPhi * x + cosPhi * y + cy),
                    CGPoint(x: cosPhi * dxdt - sinPhi * dydt, y: sinPhi * dxdt + cosPhi * dydt))
        }
        var segments: [Segment] = []
        var t = theta1
        for i in 0..<count {
            let (a, da) = onEllipse(t)
            let (b, db) = onEllipse(t + step)
            let end = i == count - 1 ? p2 : b
            segments.append(.cubic(CGPoint(x: a.x + k * da.x, y: a.y + k * da.y),
                                   CGPoint(x: b.x - k * db.x, y: b.y - k * db.y), to: end))
            t += step
        }
        return segments
    }

    private struct Scanner {
        let bytes: [UInt8]
        var index = 0

        func peek() -> UInt8? { index < bytes.count ? bytes[index] : nil }

        static func isCommand(_ b: UInt8) -> Bool {
            switch b {
            case UInt8(ascii: "M"), UInt8(ascii: "m"), UInt8(ascii: "L"), UInt8(ascii: "l"),
                 UInt8(ascii: "H"), UInt8(ascii: "h"), UInt8(ascii: "V"), UInt8(ascii: "v"),
                 UInt8(ascii: "C"), UInt8(ascii: "c"), UInt8(ascii: "S"), UInt8(ascii: "s"),
                 UInt8(ascii: "Q"), UInt8(ascii: "q"), UInt8(ascii: "T"), UInt8(ascii: "t"),
                 UInt8(ascii: "A"), UInt8(ascii: "a"), UInt8(ascii: "Z"), UInt8(ascii: "z"):
                return true
            default: return false
            }
        }

        mutating func skipSeparators() {
            while let b = peek(), b == 0x20 || b == 0x2C || b == 0x09 || b == 0x0A || b == 0x0D { index += 1 }
        }

        mutating func number() throws -> Double {
            skipSeparators()
            let begin = index
            if let b = peek(), b == UInt8(ascii: "-") || b == UInt8(ascii: "+") { index += 1 }
            var digits = false, dot = false
            while let b = peek() {
                if b >= 0x30 && b <= 0x39 { digits = true; index += 1 }
                else if b == UInt8(ascii: "."), !dot { dot = true; index += 1 }
                else { break }
            }
            if digits, let b = peek(), b == UInt8(ascii: "e") || b == UInt8(ascii: "E") {
                let save = index
                index += 1
                if let s = peek(), s == UInt8(ascii: "-") || s == UInt8(ascii: "+") { index += 1 }
                var expDigits = false
                while let d = peek(), d >= 0x30 && d <= 0x39 { expDigits = true; index += 1 }
                if !expDigits { index = save }
            }
            guard digits, let text = String(bytes: bytes[begin..<index], encoding: .ascii),
                  let value = Double(text), value.isFinite else {
                throw ParseError(description: "expected a number at \(begin)")
            }
            return value
        }

        mutating func flag() throws -> Bool {
            skipSeparators()
            guard let b = peek(), b == UInt8(ascii: "0") || b == UInt8(ascii: "1") else {
                throw ParseError(description: "expected an arc flag at \(index)")
            }
            index += 1
            return b == UInt8(ascii: "1")
        }
    }
}
