import SwiftUI

/// Marker motion from Figma `Meadow/Markers` · 05. Static by default; a skin
/// animation plays once, on select, only on the selected marker.
enum MarkerMotion {
    /// cubic-bezier(0.42, 0, 0.58, 1), 48 → 56 pt.
    static let select = Animation.timingCurve(0.42, 0, 0.58, 1, duration: 0.25)
    static let deselect = Animation.timingCurve(0.42, 0, 0.58, 1, duration: 0.20)
    /// Vinyl: Figma's 0.7 s ease-out, cubic-bezier(0.2, 0, 0, 1), over a full turn so the
    /// artwork settles upright (Figma's half turn left it upside down after every select).
    static let spin = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.7)

    /// Skin animations do not play with Reduce Motion, in Low Power Mode or
    /// in the background.
    static func mayPlay(reduceMotion: Bool, scenePhase: ScenePhase,
                        lowPower: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled) -> Bool {
        !reduceMotion && !lowPower && scenePhase == .active
    }

    /// How long `PetalBurst` stays built: the last petal is gone by then.
    static let petalsDuration: Double = 1.05

    /// One falling petal, in marker points. Times are seconds after select.
    struct Petal: Sendable {
        /// Centre where it appears, outside the left of the body.
        var start: CGPoint
        var delay: Double
        var duration: Double
        /// Degrees: Figma's start and end turn.
        var turn: (from: Double, to: Double)
        /// The fall, sampled from Figma's keyframes: (time after `delay`, offset).
        var path: [(time: Double, offset: CGSize)]
    }

    /// Three petals, never more, each gone by 0.75 s of its own life.
    static let petals: [Petal] = [
        Petal(start: CGPoint(x: 0.98, y: -3.84), delay: 0.10, duration: 0.75, turn: (30, 150),
              path: [(0.10, CGSize(width: 0.31, height: 1.37)), (0.20, CGSize(width: 1.28, height: 4.90)),
                     (0.30, CGSize(width: 2.88, height: 10.03)), (0.40, CGSize(width: 4.83, height: 16.42)),
                     (0.50, CGSize(width: 6.66, height: 23.88)), (0.60, CGSize(width: 7.96, height: 32.28)),
                     (0.70, CGSize(width: 8.59, height: 41.59)), (0.75, CGSize(width: 8.67, height: 46.67))]),
        Petal(start: CGPoint(x: 10.11, y: -13.31), delay: 0.22, duration: 0.75, turn: (-20, 100),
              path: [(0.08, CGSize(width: -0.14, height: 1.03)), (0.18, CGSize(width: -0.71, height: 4.63)),
                     (0.28, CGSize(width: -1.74, height: 10.16)), (0.38, CGSize(width: -3.07, height: 17.20)),
                     (0.48, CGSize(width: -4.38, height: 25.49)), (0.58, CGSize(width: -5.37, height: 34.88)),
                     (0.68, CGSize(width: -5.90, height: 45.32)), (0.75, CGSize(width: -6.00, height: 53.33))]),
        Petal(start: CGPoint(x: -1.51, y: 5.02), delay: 0.30, duration: 0.70, turn: (-60, 60),
              path: [(0.10, CGSize(width: 0.40, height: 1.17)), (0.20, CGSize(width: 1.67, height: 4.20)),
                     (0.30, CGSize(width: 3.76, height: 8.59)), (0.40, CGSize(width: 6.32, height: 14.08)),
                     (0.50, CGSize(width: 8.71, height: 20.47)), (0.60, CGSize(width: 10.41, height: 27.67)),
                     (0.70, CGSize(width: 11.33, height: 40.00))])
    ]
}

/// Cherry Blossom's three petals. Built only while they fall (`MarkerView`)
/// and played once as they appear.
struct PetalBurst: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(MarkerMotion.petals.indices, id: \.self) { index in
                FallingPetal(petal: MarkerMotion.petals[index])
            }
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct FallingPetal: View {
    var petal: MarkerMotion.Petal

    private struct Frame {
        var offset = CGSize.zero
        var turn: Double = 0
        var opacity: Double = 0
    }

    /// The exported petal already wears Figma's first petal's 30° turn.
    private nonisolated static let bakedTurn: Double = 30

    var body: some View {
        // Figma's petal is 9.12 × 12 at 3×; the PDF's page is its rotated bounds.
        Image("FallingPetal")
            .resizable()
            .frame(width: 10.53 / 3, height: 12.4 / 3)
            .keyframeAnimator(initialValue: Frame(turn: petal.turn.from), repeating: false) { view, frame in
                view.rotationEffect(.degrees(frame.turn - Self.bakedTurn))
                    .offset(frame.offset)
                    .opacity(frame.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.offset) {
                    LinearKeyframe(.zero, duration: petal.delay)
                    for (index, point) in petal.path.enumerated() {
                        let previous = index == 0 ? 0 : petal.path[index - 1].time
                        LinearKeyframe(point.offset, duration: point.time - previous)
                    }
                }
                KeyframeTrack(\.turn) {
                    LinearKeyframe(petal.turn.from, duration: petal.delay)
                    LinearKeyframe(petal.turn.to, duration: petal.duration)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: petal.delay)
                    CubicKeyframe(1, duration: 0.1)
                    LinearKeyframe(1, duration: petal.duration - 0.25)
                    CubicKeyframe(0, duration: 0.15)
                }
            }
            .position(petal.start)
    }
}
