import SwiftUI

/// Marker motion from Figma `Meadow/Markers` · 05 and · 10. Static by default;
/// a skin animation plays once, on select, only on the selected marker, and
/// only one at a time on the whole map (`MarkerMotionStage`).
enum MarkerMotion {
    /// cubic-bezier(0.42, 0, 0.58, 1), 48 → 56 pt.
    static let select = Animation.timingCurve(0.42, 0, 0.58, 1, duration: 0.25)
    static let deselect = Animation.timingCurve(0.42, 0, 0.58, 1, duration: 0.20)

    /// Skin animations do not play with Reduce Motion, in Low Power Mode or
    /// in the background.
    static func mayPlay(reduceMotion: Bool, scenePhase: ScenePhase,
                        lowPower: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled) -> Bool {
        !reduceMotion && !lowPower && scenePhase == .active
    }

    /// How long each animation's layers stay built: the last frame is at rest by then.
    static func duration(of animation: MarkerAnimation) -> Double {
        switch animation {
        case .petals: 1.05
        case .sparkle: 0.85
        case .record: 0.75
        case .rustle: 0.65
        }
    }

    /// Figma's cubic-bezier(0.2, 0, 0, 1): fast start, long settle.
    static let fastOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0),
                                          endControlPoint: UnitPoint(x: 0, y: 1))
    /// cubic-bezier(0.33, 0, 0.67, 1): the petals' gravity-ish fall.
    static let fall = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.33, y: 0),
                                       endControlPoint: UnitPoint(x: 0.67, y: 1))
    /// cubic-bezier(0.4, 0, 1, 1): fades out.
    static let fadeOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.4, y: 0),
                                          endControlPoint: UnitPoint(x: 1, y: 1))

    /// One falling petal or blooming sparkle, in the unscaled 48 × 66 box.
    struct Particle: Sendable {
        /// Centre where it appears.
        var start: CGPoint
        var delay: Double
        /// Points: how far it travels (petals: down; sparkles: outward from the body centre).
        var travel: CGFloat
        /// Sparkles: the star's width at peak, in points.
        var size: CGFloat = 0
    }

    /// Cherry Blossom: four petals from the left blossoms, 40 ms apart, falling
    /// 46–52 pt, all gone by 1.0 s. Positions from Figma's 0.20 s frame.
    static let petals: [Particle] = [
        Particle(start: CGPoint(x: -1.5, y: 20.6), delay: 0, travel: 46),
        Particle(start: CGPoint(x: 3.2, y: 7.6), delay: 0.04, travel: 48),
        Particle(start: CGPoint(x: -3.8, y: 34.5), delay: 0.08, travel: 50),
        Particle(start: CGPoint(x: 8.8, y: 3.2), delay: 0.12, travel: 52)
    ]
    static let petalLife = 0.95

    /// Sparkle: five particles around the ring (left, top, upper right), never
    /// over badge slot A. Peak positions and sizes from Figma's 0.30 s frame.
    static let sparkles: [Particle] = [
        Particle(start: CGPoint(x: -7.2, y: 3.1), delay: 0, travel: 3, size: 8.0),
        Particle(start: CGPoint(x: 8.5, y: -15.6), delay: 0.03, travel: 3, size: 6.1),
        Particle(start: CGPoint(x: 36.2, y: -15.8), delay: 0.06, travel: 3, size: 7.3),
        Particle(start: CGPoint(x: -8.1, y: 26.3), delay: 0.09, travel: 3, size: 5.4),
        Particle(start: CGPoint(x: 51.2, y: -1.4), delay: 0.12, travel: 3, size: 5.0)
    ]
    static let sparkleLife = 0.80

    /// Eldertree: the canopy sways +4°, −3°, +1.5°, 0 over 0.6 s.
    static let rustle: [(angle: Double, duration: Double)] = [(4, 0.12), (-3, 0.16), (1.5, 0.16), (0, 0.16)]

    /// Vinyl sleeve: the disc edge comes 4 pt out of the sleeve and back.
    static let discTravel: CGFloat = 4
    /// The disc edge's width as it peeks out, and where it meets the sleeve
    /// (x in the 48 pt box), from `DecoVinylSquare`.
    static let discEdgeWidth: CGFloat = 8.95
    static let discEdgeRight: CGFloat = 2.95
}

/// The one skin animation playing on screen. A marker that starts one takes
/// the stage; any other marker still playing stops at once.
@MainActor @Observable
final class MarkerMotionStage {
    static let shared = MarkerMotionStage()
    private(set) var current = 0

    func begin() -> Int {
        current += 1
        return current
    }
}

/// Cherry Blossom's petals. Built only while they fall and played once as they appear.
struct PetalBurst: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(MarkerMotion.petals.indices, id: \.self) { index in
                FallingPetal(petal: MarkerMotion.petals[index])
            }
        }
        .markerOverlay()
    }
}

/// Sparkle's bloom: five stars grow, turn and drift outward, then fade.
struct SparkleBurst: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(MarkerMotion.sparkles.indices, id: \.self) { index in
                BloomingSparkle(sparkle: MarkerMotion.sparkles[index])
            }
        }
        .markerOverlay()
    }
}

private extension View {
    func markerOverlay() -> some View {
        frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height, alignment: .topLeading)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct ParticleFrame {
    var offset = CGSize.zero
    var turn: Double = 0
    var scale: Double = 1
    var opacity: Double = 1
}

private struct FallingPetal: View {
    var petal: MarkerMotion.Particle
    @State private var started = false

    var body: some View {
        let life = MarkerMotion.petalLife - petal.delay
        // Figma's petal: 5.5 × 6.5 pt plus its rose edge and contact shadow (exported at 2×).
        Image("FallingPetal")
            .resizable()
            .frame(width: 11.89 / 2, height: 16.92 / 2)
            .keyframeAnimator(initialValue: ParticleFrame(opacity: 0), trigger: started) { view, frame in
                view.rotationEffect(.degrees(frame.turn)).offset(frame.offset).opacity(frame.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.offset) {
                    LinearKeyframe(.zero, duration: petal.delay)
                    // A ±4 pt sine-ish drift while it falls.
                    LinearKeyframe(CGSize(width: -4, height: petal.travel * 0.35), duration: life * 0.4,
                                   timingCurve: MarkerMotion.fall)
                    LinearKeyframe(CGSize(width: -1, height: petal.travel * 0.75), duration: life * 0.35)
                    LinearKeyframe(CGSize(width: 2, height: petal.travel), duration: life * 0.25)
                }
                KeyframeTrack(\.turn) {
                    LinearKeyframe(0, duration: petal.delay)
                    LinearKeyframe(120, duration: life)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: petal.delay)
                    LinearKeyframe(1, duration: 0.05)
                    LinearKeyframe(1, duration: 0.5 - petal.delay - 0.05)
                    LinearKeyframe(0, duration: MarkerMotion.petalLife - 0.5, timingCurve: MarkerMotion.fadeOut)
                }
            }
            .position(petal.start)
            .onAppear { started = true }
    }
}

private struct BloomingSparkle: View {
    var sparkle: MarkerMotion.Particle
    @State private var started = false

    /// Outward from the body centre, `distance` points.
    private func outward(_ distance: CGFloat) -> CGSize {
        let centre = MarkerGeometry.bodyCentre
        let across = sparkle.start.x - centre.x, down = sparkle.start.y - centre.y
        let length = max(1, hypot(across, down))
        return CGSize(width: across / length * distance, height: down / length * distance)
    }

    var body: some View {
        let life = MarkerMotion.sparkleLife - sparkle.delay
        // The exported star is 8 pt wide at peak, plus 0.5 pt of contact shadow each side.
        let side = sparkle.size / 8.03
        Image("SparkleParticle")
            .resizable()
            .frame(width: 9.035 * side, height: 10.8 * side)
            .keyframeAnimator(initialValue: ParticleFrame(offset: outward(-5), scale: 0, opacity: 1),
                              trigger: started) { view, frame in
                view.scaleEffect(frame.scale).rotationEffect(.degrees(frame.turn))
                    .offset(frame.offset).opacity(frame.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.offset) {
                    LinearKeyframe(outward(-5), duration: sparkle.delay)
                    LinearKeyframe(.zero, duration: 0.30, timingCurve: MarkerMotion.fastOut)
                    LinearKeyframe(outward(sparkle.travel), duration: life - 0.30)
                }
                KeyframeTrack(\.scale) {
                    LinearKeyframe(0, duration: sparkle.delay)
                    LinearKeyframe(1, duration: 0.30, timingCurve: MarkerMotion.fastOut)
                }
                KeyframeTrack(\.turn) {
                    LinearKeyframe(0, duration: sparkle.delay)
                    LinearKeyframe(15, duration: life)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(1, duration: sparkle.delay + 0.30)
                    LinearKeyframe(0, duration: life - 0.30, timingCurve: MarkerMotion.fadeOut)
                }
            }
            .position(sparkle.start)
            .onAppear { started = true }
    }
}
