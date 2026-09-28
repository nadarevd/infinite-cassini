import CoreGraphics
import Foundation

/// A colour in OKLab: perceptual lightness `L` (0 black … 1 white) and two
/// opponent axes, `a` (green–red) and `b` (blue–yellow).
///
/// The palette is chosen here rather than in sRGB because sRGB distances lie.
/// Two blues a designer would call identical can sit further apart than a blue
/// and a purple, so clustering in sRGB splits one colour in two and merges two
/// into one. In OKLab a step of the same size looks the same size, which is what
/// lets a single threshold ("closer than 0.08 is the same colour") mean
/// something on every cover.
struct OKLab: Equatable, Sendable {
    var L: Double
    var a: Double
    var b: Double

    init(L: Double, a: Double, b: Double) {
        self.L = L
        self.a = a
        self.b = b
    }

    /// Polar form. Lightness and chroma are what the legibility rules talk
    /// about, and hue is what the monochrome fallback rotates, so it is easier
    /// to say those things directly than to push `a` and `b` around.
    init(L: Double, chroma: Double, hue: Double) {
        self.init(L: L, a: chroma * cos(hue), b: chroma * sin(hue))
    }

    /// Colourfulness. Grey is 0; the most saturated sRGB blue is about 0.31.
    var chroma: Double { (a * a + b * b).squareRoot() }

    /// Radians. Meaningless when `chroma` is near zero, which callers check.
    var hue: Double { atan2(b, a) }

    /// ΔE_ok: plain Euclidean distance, which is the point of the space.
    func distance(to other: OKLab) -> Double {
        let dL = L - other.L, da = a - other.a, db = b - other.b
        return (dL * dL + da * da + db * db).squareRoot()
    }

    /// Distance for clustering, with colour counting three times as much as
    /// lightness.
    ///
    /// Lightness spans about 1.0 while a and b rarely leave ±0.2, so plain
    /// OKLab distance split every cover into bands of brightness and each band
    /// averaged its hues into grey: Super Shy's pinks and blues came out at
    /// chroma 0.02. Weighting the colour axes keeps a cluster to one hue.
    func clusterDistance(to other: OKLab) -> Double {
        let dL = L - other.L, da = (a - other.a) * 3, db = (b - other.b) * 3
        return (dL * dL + da * da + db * db).squareRoot()
    }
}

/// Turns a cover into the handful of colours a background can be made from.
///
/// Pure arithmetic over a `CGImage`: no UIKit, no cache, no network. That is
/// what lets `Tests/ArtworkPaletteChecks.swift` run it on macOS against images
/// it paints itself, and it is also why the same cover always yields exactly the
/// same palette. Nothing here is random, so a seed never changes colour between
/// two openings.
enum PaletteExtractor {

    /// 32×32 is 1,024 samples: plenty to find five colours, and small enough
    /// that k-means finishes well inside a frame even on the slowest device.
    static let sampleSide = 32
    static let clusterCount = 6
    static let maxIterations = 12
    /// Clusters closer than this are one colour to the eye, so they merge
    /// rather than spending two of the five slots on the same thing.
    static let mergeDistance = 0.08
    static let maxColors = 5
    static let minColors = 4

    /// The window every output colour is pulled into. White text sits on top
    /// of these, so anything lighter washes it out and anything darker turns
    /// the panel into a black hole whatever the cover was.
    static let lightnessRange = 0.35...0.72
    /// A floor, not a target. Near-grey covers get just enough colour to read
    /// as a tinted wash instead of mud; colourful covers are untouched.
    static let chromaFloor = 0.05
    static let chromaLift = 1.45
    static let maxChroma = 0.24

    /// The hue a grey is given when it has none of its own: Meadow's green
    /// (`Theme.meadowGreen`), so a black-and-white cover drifts towards the
    /// app's own colour instead of whatever `atan2(0, 0)` happens to be.
    static let achromaticHue = oklab(sRGB: (0.26, 0.78, 0.48)).hue

    // MARK: - Extraction

    /// The palette for `image`, strongest first. Empty only when the image has
    /// no opaque pixels at all, which callers treat as "no artwork".
    static func extract(from image: CGImage) -> [OKLab] {
        let pixels = samples(from: image)
        guard !pixels.isEmpty else { return [] }

        let clusters = kMeans(pixels, k: clusterCount, iterations: maxIterations)
        let total = Double(pixels.count)

        // Population alone would hand the palette to the background of every
        // cover: a small red logo on a big grey field is still the colour the
        // cover is remembered by. `score` softens population rather than
        // dropping it, so a speck of neon still cannot outvote the whole image.
        var scored = clusters.map { cluster -> (colour: OKLab, weight: Double, score: Double) in
            let weight = Double(cluster.population) / total
            return (cluster.centroid, weight, score(cluster.centroid, weight))
        }
        scored.sort(by: { $0.score > $1.score })

        var merged: [(colour: OKLab, weight: Double)] = []
        for candidate in scored {
            if let index = merged.firstIndex(where: {
                $0.colour.distance(to: candidate.colour) < mergeDistance
            }) {
                let existing = merged[index]
                let sum = existing.weight + candidate.weight
                merged[index] = (
                    mix(existing.colour, candidate.colour, t: candidate.weight / sum),
                    sum)
            } else {
                merged.append((candidate.colour, candidate.weight))
            }
        }
        // Merging moved weight around, so rank again before cutting to five.
        merged.sort(by: { score($0.colour, $0.weight) > score($1.colour, $1.weight) })

        var palette: [OKLab] = []
        for entry in merged.prefix(maxColors) {
            let legible = legible(entry.colour)
            // Clamping lightness can land two different colours on the same
            // spot (a near-black and a dark navy both become the floor), so
            // de-duplicate after, not before.
            if !palette.contains(where: { $0.distance(to: legible) < mergeDistance / 2 }) {
                palette.append(legible)
            }
        }

        return padded(palette)
    }

    /// Every opaque pixel of `image`, redrawn at `sampleSide`² and converted
    /// to OKLab. Redrawing into a context of our own choosing is what makes the
    /// input format irrelevant: indexed, CMYK, 16-bit and P3 covers all arrive
    /// here as the same premultiplied sRGB bytes.
    static func samples(from image: CGImage) -> [OKLab] {
        let side = sampleSide
        let bytesPerRow = side * 4
        var bytes = [UInt8](repeating: 0, count: side * bytesPerRow)
        let drawn: Bool = bytes.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(
                    data: buffer.baseAddress, width: side, height: side,
                    bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return [] }

        var result: [OKLab] = []
        result.reserveCapacity(side * side)
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            let alpha = Double(bytes[offset + 3]) / 255
            // Half-transparent pixels are mostly whatever sits behind the
            // cover, not the cover, and premultiplied edges would drag every
            // cluster towards black.
            guard alpha >= 0.5 else { continue }
            let r = Double(bytes[offset]) / 255 / alpha
            let g = Double(bytes[offset + 1]) / 255 / alpha
            let b = Double(bytes[offset + 2]) / 255 / alpha
            result.append(oklab(sRGB: (min(r, 1), min(g, 1), min(b, 1))))
        }
        return result
    }

    // MARK: - Clustering

    /// Lloyd's k-means with deterministic seeding.
    ///
    /// k-means++ normally picks seeds at random, which would make the same
    /// cover come out differently on different days. This keeps its intent (seeds
    /// spread across the colours actually present) without the dice: start at the
    /// pixel that is brightest and most colourful together, then repeatedly take
    /// the pixel furthest from every seed so far. Seeding stops early when every
    /// pixel is already on a seed, so a two-colour image gives two clusters, not
    /// six copies of them.
    static func kMeans(_ points: [OKLab], k: Int, iterations: Int)
        -> [(centroid: OKLab, population: Int)]
    {
        guard !points.isEmpty, k > 0 else { return [] }

        var first = 0
        var best = -Double.infinity
        for (index, point) in points.enumerated() {
            let value = point.L * point.chroma
            if value > best { best = value; first = index }
        }
        var centroids = [points[first]]

        var nearest = points.map { $0.clusterDistance(to: centroids[0]) }
        while centroids.count < k {
            var far = 0
            var farthest = 0.0
            for (index, distance) in nearest.enumerated() where distance > farthest {
                farthest = distance
                far = index
            }
            guard farthest > 1e-6 else { break }
            let seed = points[far]
            centroids.append(seed)
            for index in points.indices {
                nearest[index] = min(nearest[index], points[index].clusterDistance(to: seed))
            }
        }

        var assignment = [Int](repeating: -1, count: points.count)
        for _ in 0..<max(1, iterations) {
            var changed = false
            for (index, point) in points.enumerated() {
                var closest = 0
                var closestDistance = Double.infinity
                for (c, centroid) in centroids.enumerated() {
                    let distance = point.clusterDistance(to: centroid)
                    if distance < closestDistance { closestDistance = distance; closest = c }
                }
                if assignment[index] != closest { assignment[index] = closest; changed = true }
            }

            var sums = [(L: Double, a: Double, b: Double, n: Int)](
                repeating: (0, 0, 0, 0), count: centroids.count)
            for (index, point) in points.enumerated() {
                let c = assignment[index]
                sums[c].L += point.L
                sums[c].a += point.a
                sums[c].b += point.b
                sums[c].n += 1
            }
            for c in centroids.indices where sums[c].n > 0 {
                let n = Double(sums[c].n)
                centroids[c] = OKLab(L: sums[c].L / n, a: sums[c].a / n, b: sums[c].b / n)
            }
            if !changed { break }
        }

        var populations = [Int](repeating: 0, count: centroids.count)
        for c in assignment { populations[c] += 1 }
        return zip(centroids, populations)
            .filter { $0.1 > 0 }
            .map { (centroid: $0.0, population: $0.1) }
    }

    // MARK: - Legibility

    /// Pulls a colour into the band white text stays readable on, and gives a
    /// near-grey just enough colour to not look dirty.
    ///
    /// Real colours are lifted by `chromaLift` as well: the wash is drawn at 60%
    /// under a 60% black layer, and at the cover's own saturation it read as
    /// grey. `sRGB(_:)` gamut-maps anything the lift pushes out of range.
    static func legible(_ colour: OKLab) -> OKLab {
        let L = min(max(colour.L, lightnessRange.lowerBound), lightnessRange.upperBound)
        let hue = colour.chroma < 0.02 ? achromaticHue : colour.hue
        let chroma = min(max(colour.chroma * chromaLift, chromaFloor), maxChroma)
        return OKLab(L: L, chroma: chroma, hue: hue)
    }

    /// A background built from one or two colours is a flat fill with a
    /// vignette. Neighbours a little either side of the strongest colour's hue
    /// give the mesh something to move between while still reading as that
    /// cover's colour.
    static func padded(_ palette: [OKLab]) -> [OKLab] {
        guard let anchor = palette.first, palette.count < minColors else { return palette }
        let degree = Double.pi / 180
        let neighbours: [(hue: Double, lightness: Double)] = [
            (+25 * degree, +0.07),
            (-25 * degree, -0.07),
            (+50 * degree, -0.03),
            (0, +0.14),
            (-50 * degree, +0.03),
        ]
        var result = palette
        for step in neighbours where result.count < minColors {
            let L = min(max(anchor.L + step.lightness, lightnessRange.lowerBound),
                        lightnessRange.upperBound)
            let candidate = OKLab(L: L, chroma: anchor.chroma, hue: anchor.hue + step.hue)
            if !result.contains(where: { $0.distance(to: candidate) < 0.02 }) {
                result.append(candidate)
            }
        }
        return result
    }

    /// The same hue and chroma, lower. For the mesh corners, where a darker
    /// frame is what makes the moving blobs read as depth rather than a flat
    /// gradient.
    static func darkened(_ colour: OKLab, by amount: Double = 0.12) -> OKLab {
        OKLab(L: max(colour.L - amount, 0.18), a: colour.a, b: colour.b)
    }

    // MARK: - Conversions

    typealias RGB = (r: Double, g: Double, b: Double)

    static func linear(fromSRGB channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }

    static func sRGB(fromLinear channel: Double) -> Double {
        channel <= 0.0031308 ? channel * 12.92 : 1.055 * pow(channel, 1 / 2.4) - 0.055
    }

    /// Björn Ottosson's matrices, from gamma-encoded sRGB in 0…1.
    static func oklab(sRGB rgb: RGB) -> OKLab {
        let r = linear(fromSRGB: rgb.r), g = linear(fromSRGB: rgb.g), b = linear(fromSRGB: rgb.b)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return OKLab(
            L: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            a: 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            b: 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    /// Linear sRGB, unclamped: out-of-gamut colours come back outside 0…1,
    /// which is how `sRGB(_:)` knows to pull them in.
    static func linearRGB(_ lab: OKLab) -> RGB {
        let l = pow(lab.L + 0.3963377774 * lab.a + 0.2158037573 * lab.b, 3)
        let m = pow(lab.L - 0.1055613458 * lab.a - 0.0638541728 * lab.b, 3)
        let s = pow(lab.L - 0.0894841775 * lab.a - 1.2914855480 * lab.b, 3)
        return (
            +4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    }

    /// Gamma-encoded sRGB in 0…1, ready for `Color(.sRGB, …)`.
    ///
    /// Raising lightness or chroma can push a colour outside what a screen can
    /// show. Clipping each channel would shift its hue (a too-bright blue clips
    /// towards cyan), so this lowers chroma instead until it fits, keeping the
    /// hue and lightness the palette asked for.
    static func sRGB(_ lab: OKLab) -> RGB {
        func inGamut(_ rgb: RGB) -> Bool {
            let range = -0.0001...1.0001
            return range.contains(rgb.r) && range.contains(rgb.g) && range.contains(rgb.b)
        }
        var linear = linearRGB(lab)
        if !inGamut(linear) {
            var low = 0.0, high = lab.chroma
            let hue = lab.hue
            for _ in 0..<20 {
                let mid = (low + high) / 2
                if inGamut(linearRGB(OKLab(L: lab.L, chroma: mid, hue: hue))) { low = mid } else { high = mid }
            }
            linear = linearRGB(OKLab(L: lab.L, chroma: low, hue: hue))
        }
        func encode(_ channel: Double) -> Double { sRGB(fromLinear: min(max(channel, 0), 1)) }
        return (encode(linear.r), encode(linear.g), encode(linear.b))
    }

    // MARK: - Helpers

    /// Population, softened, times colourfulness. The softening is what lets
    /// a vivid accent covering a few percent of the cover beat a grey field ten
    /// times its size; a speck of one percent still cannot.
    private static func score(_ colour: OKLab, _ weight: Double) -> Double {
        pow(weight, 0.6) * (0.02 + colour.chroma)
    }

    private static func mix(_ from: OKLab, _ to: OKLab, t: Double) -> OKLab {
        OKLab(L: from.L + (to.L - from.L) * t,
              a: from.a + (to.a - from.a) * t,
              b: from.b + (to.b - from.b) * t)
    }
}
