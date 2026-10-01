import SwiftUI

/// Builds a `Path` from SVG path data, so illustrations can be carried over
/// from the design file exactly rather than redrawn by eye.
///
/// Deliberately small: absolute `M`, `L`, `H`, `V`, `C`, `Q` and `Z`, which is
/// everything the Meadow illustrations use. Anything else is a programming
/// error in a literal, so it traps in debug rather than drawing half a shape.
enum SVGPath {
    static func path(_ data: String) -> Path {
        var path = Path()
        var tokens = Tokenizer(data)
        var command: Character = "M"
        var current = CGPoint.zero

        while let token = tokens.next() {
            if case .command(let c) = token { command = c }
            else { tokens.pushBack(token) }

            switch command {
            case "M":
                current = tokens.point(); path.move(to: current)
                command = "L" // implicit lineto after the first moveto pair
            case "L":
                current = tokens.point(); path.addLine(to: current)
            case "H":
                current.x = tokens.number(); path.addLine(to: current)
            case "V":
                current.y = tokens.number(); path.addLine(to: current)
            case "C":
                let c1 = tokens.point(), c2 = tokens.point(); current = tokens.point()
                path.addCurve(to: current, control1: c1, control2: c2)
            case "Q":
                let c = tokens.point(); current = tokens.point()
                path.addQuadCurve(to: current, control: c)
            case "Z":
                path.closeSubpath()
            default:
                assertionFailure("Unsupported SVG path command \(command)")
                return path
            }
        }
        return path
    }

    private struct Tokenizer {
        enum Token { case command(Character), number(CGFloat) }

        private var tokens: [Token]
        private var index = 0

        init(_ data: String) {
            var result: [Token] = []
            var number = ""
            func flush() {
                if let value = Double(number) { result.append(.number(CGFloat(value))) }
                number = ""
            }
            for character in data {
                if character.isLetter, character != "e" {
                    flush(); result.append(.command(character))
                } else if character == "-", !number.isEmpty, number.last != "e" {
                    flush(); number.append(character)
                } else if character.isNumber || character == "." || character == "-" || character == "e" {
                    number.append(character)
                } else {
                    flush()
                }
            }
            flush()
            tokens = result
        }

        mutating func next() -> Token? {
            guard index < tokens.count else { return nil }
            defer { index += 1 }
            return tokens[index]
        }

        mutating func pushBack(_ token: Token) { index -= 1 }

        mutating func number() -> CGFloat {
            guard case .number(let value)? = next() else {
                assertionFailure("Expected a number in SVG path data"); return 0
            }
            return value
        }

        mutating func point() -> CGPoint { CGPoint(x: number(), y: number()) }
    }
}
