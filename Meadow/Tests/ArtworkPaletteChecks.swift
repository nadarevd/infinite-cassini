import Foundation
import CoreGraphics

/// Standalone checks for the album-colour palette: no app bundle, network, or
/// simulator.
///
/// The extractor is pure arithmetic over a `CGImage`, so every case here paints
/// its own image and knows the right answer in advance. The two things that
/// matter most are that the same cover always gives the same colours (a seed
/// must not change colour between two openings) and that no cover, however
/// dull, gives a background white text cannot sit on.
@main
struct ArtworkPaletteChecks {

    static let red: (Double, Double, Double) = (1, 0, 0)
    static let blue: (Double, Double, Double) = (0, 0, 1)

    static func main() {
        // MARK: Conversions

        let white = PaletteExtractor.oklab(sRGB: (1, 1, 1))
        check(abs(white.L - 1) < 1e-4 && white.chroma < 1e-4, "sRGB white is OKLab L 1, no chroma")

        let black = PaletteExtractor.oklab(sRGB: (0, 0, 0))
        check(abs(black.L) < 1e-6, "sRGB black is OKLab L 0")

        for sample in [(0.8, 0.2, 0.1), (0.1, 0.5, 0.9), (0.26, 0.78, 0.48), (0.5, 0.5, 0.5)] {
            let back = PaletteExtractor.sRGB(PaletteExtractor.oklab(sRGB: sample))
            check(abs(back.r - sample.0) < 1e-4 && abs(back.g - sample.1) < 1e-4
                  && abs(back.b - sample.2) < 1e-4,
                  "sRGB \(sample) survives a round trip through OKLab")
        }

        // Out of gamut on purpose: sRGB cannot show this. The answer has to be
        // a real colour, and still blue rather than clipped towards cyan.
        let tooBlue = PaletteExtractor.sRGB(OKLab(L: 0.7, chroma: 0.3, hue: blueHue))
        check([tooBlue.r, tooBlue.g, tooBlue.b].allSatisfy { (0...1).contains($0) },
              "an out-of-gamut colour comes back inside 0…1")
        check(tooBlue.b > tooBlue.r && tooBlue.b > tooBlue.g, "gamut mapping keeps a blue blue")

        // MARK: Determinism

        let noisy = image(side: 64) { x, y in
            // A fixed hash, not a random number generator: the image itself
            // must be the same on every run for "same output" to mean anything.
            let h = (x &* 73_856_093) ^ (y &* 19_349_663)
            return (Double(h & 0xFF) / 255, Double((h >> 8) & 0xFF) / 255, Double((h >> 16) & 0xFF) / 255)
        }
        let first = PaletteExtractor.extract(from: noisy)
        let second = PaletteExtractor.extract(from: noisy)
        check(first == second, "the same image gives exactly the same palette twice")
        check((4...5).contains(first.count), "a busy image gives four or five colours")

        let pixels = PaletteExtractor.samples(from: noisy)
        let clustersA = PaletteExtractor.kMeans(pixels, k: 6, iterations: 12)
        let clustersB = PaletteExtractor.kMeans(pixels, k: 6, iterations: 12)
        check(clustersA.map(\.centroid) == clustersB.map(\.centroid)
              && clustersA.map(\.population) == clustersB.map(\.population),
              "k-means is deterministic, seeds included")
        check(clustersA.map(\.population).reduce(0, +) == pixels.count,
              "every sampled pixel lands in exactly one cluster")

        // MARK: Two colours

        let halves = image(side: 64) { x, _ in x < 32 ? red : blue }
        let split = PaletteExtractor.extract(from: halves)
        let splitRGB = split.map(PaletteExtractor.sRGB)
        check(splitRGB.contains { $0.r > 0.5 && $0.r > $0.g + 0.3 && $0.r > $0.b + 0.3 },
              "half red, half blue yields a red")
        check(splitRGB.contains { $0.b > 0.5 && $0.b > $0.r + 0.3 && $0.b > $0.g + 0.3 },
              "half red, half blue yields a blue")
        check(split.count >= 4, "a two-colour cover is padded to at least four colours")

        let clusters = PaletteExtractor.kMeans(PaletteExtractor.samples(from: halves), k: 6, iterations: 12)
        check(clusters.count == 2, "two flat colours make two clusters, not six copies")

        // A small bright logo on a big dull field: the field is the population,
        // but the logo is what the cover is remembered by. It must make the cut.
        let logo = image(side: 64) { x, y in
            (24..<40).contains(x) && (24..<40).contains(y) ? red : (0.35, 0.35, 0.37)
        }
        let logoRGB = PaletteExtractor.extract(from: logo).map(PaletteExtractor.sRGB)
        check(logoRGB.contains { $0.r > $0.g + 0.3 && $0.r > $0.b + 0.3 },
              "a small vivid logo on a grey field still shows up")

        // MARK: Grey and extremes

        for (name, level) in [("mid grey", 0.5), ("black", 0.0), ("white", 1.0)] {
            let flat = PaletteExtractor.extract(from: image(side: 32) { _, _ in (level, level, level) })
            check(flat.count >= 3, "a flat \(name) cover still gives at least three colours")
            check(flat.allSatisfy { PaletteExtractor.lightnessRange.contains($0.L) },
                  "a flat \(name) cover stays in the lightness white text reads on")
            check(flat.allSatisfy { $0.chroma >= PaletteExtractor.chromaFloor - 1e-9 },
                  "a flat \(name) cover is tinted, not mud")
            check(Set(flat.map { "\($0.L)|\($0.a)|\($0.b)" }).count == flat.count,
                  "a flat \(name) cover's colours are distinct")
        }

        let dark = PaletteExtractor.extract(from: image(side: 32) { x, _ in x < 16 ? (0.05, 0.02, 0.1) : (0.02, 0.02, 0.02) })
        check(dark.allSatisfy { PaletteExtractor.lightnessRange.contains($0.L) },
              "a near-black cover is lifted into range")

        // MARK: Transparency

        let clear = image(side: 32, alpha: 0) { _, _ in red }
        check(PaletteExtractor.extract(from: clear).isEmpty,
              "a fully transparent image gives no colours, so the caller falls back")

        let halfClear = image(side: 32) { x, _ in x < 16 ? red : blue } alpha: { x, _ in x < 16 ? 0.2 : 1 }
        let halfClearRGB = PaletteExtractor.extract(from: halfClear).map(PaletteExtractor.sRGB)
        check(halfClearRGB.first.map { $0.b > $0.r } ?? false,
              "near-transparent pixels are ignored: the opaque blue leads")

        print("Passed \(passed) artwork palette checks.")
    }

    // MARK: - Fixtures

    static let blueHue = PaletteExtractor.oklab(sRGB: (0, 0, 1)).hue

    /// A square sRGB image painted pixel by pixel. `y` counts from the top.
    static func image(side: Int,
                      alpha: Double = 1,
                      _ colour: (Int, Int) -> (Double, Double, Double)) -> CGImage {
        image(side: side, colour, alpha: { _, _ in alpha })
    }

    static func image(side: Int,
                      _ colour: (Int, Int) -> (Double, Double, Double),
                      alpha: (Int, Int) -> Double) -> CGImage {
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        for y in 0..<side {
            for x in 0..<side {
                let (r, g, b) = colour(x, y)
                let a = alpha(x, y)
                let offset = (y * side + x) * 4
                // Premultiplied, to match the bitmap info below.
                bytes[offset] = UInt8((r * a * 255).rounded())
                bytes[offset + 1] = UInt8((g * a * 255).rounded())
                bytes[offset + 2] = UInt8((b * a * 255).rounded())
                bytes[offset + 3] = UInt8((a * 255).rounded())
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }

    // MARK: - Harness

    private static var passed = 0

    private static func check(_ condition: @autoclosure () -> Bool, _ name: String) {
        if !condition() { fail(name) }
        passed += 1
    }

    private static func fail(_ name: String) -> Never {
        FileHandle.standardError.write(Data("Failed: \(name)\n".utf8))
        exit(1)
    }
}
