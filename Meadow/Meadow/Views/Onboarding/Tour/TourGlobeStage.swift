import SwiftUI
import CoreLocation

/// The closing scene: the globe, the sky behind it, and the attribution the
/// snapshot obliges us to show.
struct TourGlobeStage: View {
    var seeds: [TourFixtures.WorldSeed] = TourFixtures.worldSeeds
    var isSpinning: Bool
    /// Set to fall out of orbit onto a place.
    var focus: CLLocationCoordinate2D? = nil
    var descent: Double = 1.25
    /// Room the copy above the globe occupies, so the globe sits below the
    /// headline rather than behind it on short screens or at large text sizes.
    var topInset: CGFloat = 0
    /// Room the controls below the globe occupy.
    var bottomInset: CGFloat = 0

    var body: some View {
        ZStack {
            starfield
            if topInset > 0 || bottomInset > 0 {
                // Laid out in the space the chrome leaves, as a square that
                // fits it, so the sphere shrinks before it reaches the copy
                // instead of relying on a fixed offset that suits one screen.
                globe
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, topInset)
                    .padding(.bottom, bottomInset)
            } else {
                // Full frame, so a descent can fill the screen unclipped.
                globe
                    .padding(.bottom, 34)
            }
        }
    }

    private var globe: some View {
        TourGlobeView(seeds: seeds, isSpinning: isSpinning, focus: focus, descent: descent)
    }

    /// Space. Generated from a fixed seed so it is the same sky on every run
    /// and never reshuffles on a redraw.
    private var starfield: some View {
        Canvas { context, size in
            var rng = SeededGenerator(seed: 0x5EED_1A11)
            for _ in 0..<150 {
                let x = Double.random(in: 0...size.width, using: &rng)
                let y = Double.random(in: 0...size.height, using: &rng)
                let radius = Double.random(in: 0.3...1.1, using: &rng)
                let alpha = Double.random(in: 0.18...0.85, using: &rng)
                context.fill(
                    Path(ellipseIn: CGRect(x: x - radius, y: y - radius,
                                           width: radius * 2, height: radius * 2)),
                    with: .color(.white.opacity(alpha)))
            }
        }
        .background {
            RadialGradient(
                colors: [Color(red: 0.06, green: 0.08, blue: 0.16),
                         Color(red: 0.01, green: 0.01, blue: 0.04)],
                center: .center, startRadius: 0, endRadius: 380)
        }
    }
}

/// SplitMix64. Small, fast, and — the only property that matters here —
/// identical every launch.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
