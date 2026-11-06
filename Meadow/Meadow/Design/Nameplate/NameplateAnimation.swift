import CoreGraphics
import Foundation

/// The fixed set of nameplate animations, evaluated at a time in seconds.
/// Each kind reproduces one @keyframes rule of the approved prototype
/// (scripts/nameplates/generators.mjs, KEYFRAMES_CSS): the same keyframe
/// percentages, CSS timing per keyframe interval (linear or ease-in-out,
/// cubic-bezier(.42, 0, .58, 1)), iteration and negative delays.
enum NameplateAnimator {
    struct Sample: Equatable {
        /// Local transform, origin already applied. Nil: the node's own.
        var transform: CGAffineTransform?
        /// Replaces the node's own opacity. Nil: the node's own.
        var opacity: Double?
        /// cyc: fill; cycs: stroke.
        var color: NameplateColor?
    }

    typealias Animation = NameplateScene.Animation

    /// Position in the current cycle, 0..<1, or nil before a positive delay
    /// has elapsed (CSS fill-mode none: the animation is not applied).
    static func progress(_ anim: Animation, at time: Double) -> Double? {
        guard anim.dur > 0 else { return nil }
        let elapsed = time - anim.delay
        if elapsed < 0 { return nil }
        let cycles = elapsed / anim.dur
        return cycles - cycles.rounded(.down)
    }

    /// Precomputed colours for cyc and cycs, so evaluation does not parse.
    static func colors(_ anim: Animation) -> [NameplateColor] {
        (anim.colors ?? []).compactMap(NameplateColor.init(hex:))
    }

    static func sample(_ anim: Animation, at time: Double, colors: [NameplateColor] = []) -> Sample {
        guard anim.kind != .unknown, let p = progress(anim, at: time) else { return Sample() }
        let ease = anim.ease
        let ox = anim.origin?.first ?? 0, oy = anim.origin.flatMap { $0.count > 1 ? $0[1] : nil } ?? 0
        func around(_ m: CGAffineTransform) -> CGAffineTransform {
            // translate(origin) · m · translate(-origin)
            CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d,
                              tx: m.tx + ox - (m.a * ox + m.c * oy),
                              ty: m.ty + oy - (m.b * ox + m.d * oy))
        }
        func k(_ keys: [Double], _ values: [Double]) -> Double { keyframes(p, keys, values, ease) }

        switch anim.kind {
        case .drift:
            return Sample(transform: translate(-anim.param("w", 200) * k([0, 1], [0, 1]), 0))
        case .fly:
            return Sample(transform: translate(-anim.param("w", 240) * k([0, 1], [0, 1]), 0))
        case .fall:
            let e = k([0, 1], [0, 1])
            let m = translate(anim.param("dx", 0) * e, anim.param("dy", 70) * e)
                .rotatedBy(degrees: anim.param("r", 0) * e)
            return Sample(transform: around(m), opacity: k([0, 0.1, 0.85, 1], [0, 1, 1, 0]))
        case .twinkle:
            let s = k([0, 0.5, 1], [0.7, 1, 0.7])
            return Sample(transform: around(scale(s, s)), opacity: k([0, 0.5, 1], [0.25, 1, 0.25]))
        case .sway:
            let s = anim.param("s", 3)
            return Sample(transform: around(rotation(degrees: k([0, 0.5, 1], [-s, s, -s]))))
        case .bob:
            let b = anim.param("b", 2)
            return Sample(transform: translate(0, k([0, 0.5, 1], [0, b, 0])))
        case .ripple:
            let s = k([0, 1], [0.1, 1])
            return Sample(transform: around(scale(s, s)), opacity: k([0, 1], [0.9, 0]))
        case .rise:
            let e = k([0, 1], [0, 1])
            return Sample(transform: translate(anim.param("dx", 0) * e, anim.param("dy", -24) * e),
                          opacity: k([0, 0.2, 0.8, 1], [0, 1, 1, 0]))
        case .flash:
            return Sample(opacity: k([0, 0.62, 0.64, 0.66, 0.68, 0.72, 1], [0, 0, 1, 0.3, 0.9, 0, 0]))
        case .blink:
            return Sample(opacity: k([0, 0.45, 0.5, 0.55, 1], [1, 1, 0.15, 1, 1]))
        case .pulse:
            let lo = anim.param("lo", 0.5)
            return Sample(opacity: k([0, 0.5, 1], [lo, 1, lo]))
        case .shimmer:
            return Sample(transform: around(scale(k([0, 0.5, 1], [0.6, 1.15, 0.6]), 1)),
                          opacity: k([0, 0.5, 1], [0.3, 0.9, 0.3]))
        case .curtain:
            let v = k([0, 0.5, 1], [0, 1, 0])
            // translateX(x) skewX(k) scaleY(1.08)
            let m = translate(anim.param("x", 6) * v, 0)
                .concatenatingLocal(skewX(degrees: anim.param("k", 6) * v))
                .concatenatingLocal(scale(1, 1 + 0.08 * v))
            return Sample(transform: around(m))
        case .flame:
            // scaleY(s) skewX(k)
            let s = k([0, 0.33, 0.66, 1], [1, 1.25, 0.85, 1])
            let skew = k([0, 0.33, 0.66, 1], [0, -6, 5, 0])
            return Sample(transform: around(scale(1, s).concatenatingLocal(skewX(degrees: skew))))
        case .rays:
            return Sample(transform: around(rotation(degrees: k([0, 0.5, 1], [-2, 2, -2]))),
                          opacity: k([0, 0.5, 1], [0.35, 0.8, 0.35]))
        case .cyc, .cycs:
            let palette = colors.count == 4 ? colors : Self.colors(anim)
            guard palette.count == 4 else { return Sample() }
            return Sample(color: colorKeyframes(p, palette, ease))
        case .slide:
            return Sample(transform: translate(0, 32 * k([0, 1], [0, 1])),
                          opacity: k([0, 0.15, 0.85, 1], [0, 1, 1, 0]))
        case .gust:
            let e = k([0, 1], [0, 1])
            return Sample(transform: translate(-80 * e, -4 * e), opacity: k([0, 0.2, 0.8, 1], [0, 1, 0.8, 0]))
        case .shoot:
            // transform keyframes 0%, 80%, 92%; at 100% it returns to none.
            let x = k([0, 0.8, 0.92, 1], [0, 0, -60, 0]), y = k([0, 0.8, 0.92, 1], [0, 0, 22, 0])
            return Sample(transform: translate(x, y), opacity: k([0, 0.8, 0.82, 0.92, 1], [0, 0, 1, 0, 0]))
        case .unknown:
            return Sample()
        }
    }

    // MARK: - Keyframes and easing

    /// Value at progress p for keyframes at `keys` (ascending, 0...1), with the
    /// timing function applied inside each interval, as CSS does.
    static func keyframes(_ p: Double, _ keys: [Double], _ values: [Double],
                          _ ease: Animation.Ease) -> Double {
        var i = 0
        while i < keys.count - 2 && p >= keys[i + 1] { i += 1 }
        let span = keys[i + 1] - keys[i]
        let local = span > 0 ? min(1, max(0, (p - keys[i]) / span)) : 1
        return values[i] + (values[i + 1] - values[i]) * eased(local, ease)
    }

    static func colorKeyframes(_ p: Double, _ c: [NameplateColor], _ ease: Animation.Ease) -> NameplateColor {
        // 0% c1, 25% c2, 50% c3, 75% c4, 100% c1
        let scaled = p * 4
        let i = min(3, Int(scaled))
        let next = c[(i + 1) % 4]
        return c[i].mixed(with: next, eased(scaled - Double(i), ease))
    }

    static func eased(_ x: Double, _ ease: Animation.Ease) -> Double {
        switch ease {
        case .linear: return x
        case .easeInOut: return cubicBezier(x, 0.42, 0, 0.58, 1)
        }
    }

    /// CSS cubic-bezier(x1, y1, x2, y2) at input x.
    static func cubicBezier(_ x: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        let cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx
        let cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by
        func sx(_ t: Double) -> Double { ((ax * t + bx) * t + cx) * t }
        func dsx(_ t: Double) -> Double { (3 * ax * t + 2 * bx) * t + cx }
        var t = x
        for _ in 0..<8 {
            let err = sx(t) - x
            if abs(err) < 1e-7 { break }
            let d = dsx(t)
            if abs(d) < 1e-6 { break }
            t -= err / d
        }
        if t < 0 || t > 1 || abs(sx(t) - x) > 1e-5 { // bisection fallback
            var lo = 0.0, hi = 1.0
            t = x
            for _ in 0..<40 {
                let v = sx(t)
                if abs(v - x) < 1e-7 { break }
                if v < x { lo = t } else { hi = t }
                t = (lo + hi) / 2
            }
        }
        return ((ay * t + by) * t + cy) * t
    }

    // MARK: - Matrices (SVG order: the right-most applies first)

    private static func translate(_ x: Double, _ y: Double) -> CGAffineTransform {
        CGAffineTransform(translationX: x, y: y)
    }
    private static func scale(_ x: Double, _ y: Double) -> CGAffineTransform {
        CGAffineTransform(scaleX: x, y: y)
    }
    private static func rotation(degrees: Double) -> CGAffineTransform {
        CGAffineTransform(rotationAngle: degrees * .pi / 180)
    }
    private static func skewX(degrees: Double) -> CGAffineTransform {
        CGAffineTransform(a: 1, b: 0, c: tan(degrees * .pi / 180), d: 1, tx: 0, ty: 0)
    }
}

extension CGAffineTransform {
    /// self · other, where `other` applies first (CSS / SVG function lists).
    func concatenatingLocal(_ other: CGAffineTransform) -> CGAffineTransform {
        other.concatenating(self)
    }

    fileprivate func rotatedBy(degrees: Double) -> CGAffineTransform {
        concatenatingLocal(CGAffineTransform(rotationAngle: degrees * .pi / 180))
    }
}
