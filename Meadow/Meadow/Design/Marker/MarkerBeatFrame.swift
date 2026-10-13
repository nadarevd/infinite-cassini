import SwiftUI

/// Where a marker is at one instant of a lifecycle beat (Figma
/// `Meadow/Markers` · 13). A pure function of time, so a `TimelineView` draws
/// it and tests read it; all scale is about the terminal, so the coordinate
/// never moves.
struct MarkerBeatFrame: Equatable {
    var scale: CGFloat = 1
    var opacity: Double = 1
    /// Points; negative is up (the collect pluck).
    var lift: CGFloat = 0
    /// A cluster's count bubble.
    var countScale: CGFloat = 1
    /// The soil ring: a flat 3:1 ellipse on the terminal, `ringWidth` wide.
    var ringWidth: CGFloat = 0
    var ringOpacity: Double = 0
    /// The falling seed of your own plant, `seedY` above the terminal.
    var seedY: CGFloat = 0
    var seedOpacity: Double = 0
    /// The collect's reward sprout: grown 0...1, risen in points.
    var sproutGrowth: CGFloat = 0
    var sproutRise: CGFloat = 0
    var sproutOpacity: Double = 0
    /// A reveal's face (07d); nil at rest, when only the artwork draws.
    var face: FaceTurn?

    /// The two faces mid-reveal. The mystery face lies over the artwork; each
    /// turns about its vertical centre, so `scaleX` 0 is edge-on.
    struct FaceTurn: Equatable {
        var mysteryScaleX: CGFloat = 1
        var mysteryOpacity: Double = 1
        var artworkScaleX: CGFloat = 1
    }

    var drawsGround: Bool { ringOpacity > 0 || seedOpacity > 0 || sproutOpacity > 0 }

    /// The frame of `beat` at `date`; at rest without one. Before its delay a
    /// beat holds its first frame, so a sprouting marker never flashes in full.
    /// `style` is the skin's (`MarkerSkinDefinition.lifecycle`).
    init(_ beat: MarkerBeat?, at date: Date, style: MarkerLifecycleStyle = .sprout) {
        guard let beat else { return }
        let time = min(max(0, date.timeIntervalSince(beat.start) - beat.delay), beat.duration)
        if beat.isReduced {
            self = Self.reduced(beat.kind, time, beat.duration)
            return
        }
        switch style {
        case .sprout: self = Self.full(beat.kind, time)
        }
    }

    init() {}

    private static func reduced(_ kind: MarkerBeat.Kind, _ time: Double, _ duration: Double) -> MarkerBeatFrame {
        var frame = MarkerBeatFrame()
        let progress = duration > 0 ? time / duration : 1
        switch kind {
        case .enter, .enterFade, .planted, .plantedLive: frame.opacity = progress
        case .leave, .expire: frame.opacity = 1 - progress
        case .reveal, .revealFade: frame.face = FaceTurn(mysteryOpacity: 1 - progress)
        // The body's own 200 ms cross-fade to 0.5 (`MarkerView`) is the whole beat.
        case .collected, .collectFailed, .countPulse: break
        }
        return frame
    }

    private static func full(_ kind: MarkerBeat.Kind, _ time: Double) -> MarkerBeatFrame {
        switch kind {
        case .enter: return sprout(time)
        case .enterFade:
            var frame = MarkerBeatFrame()
            frame.opacity = time / 0.15
            return frame
        case .leave: return fade(time)
        case .expire: return sink(time)
        case .planted: return planted(time)
        case .plantedLive: return plantedLive(time)
        case .collected: return pluck(time, reward: true)
        case .collectFailed: return pluck(time, reward: false)
        case .countPulse:
            var frame = MarkerBeatFrame()
            frame.countScale = 1 + 0.08 * sin(.pi * min(1, time / 0.24))
            return frame
        case .reveal: return reveal(time)
        case .revealFade:
            var frame = MarkerBeatFrame()
            frame.face = FaceTurn(mysteryOpacity: 1 - phase(time, 0, 0.2))
            return frame
        }
    }

    // MARK: - Curves

    private static let enterSpring = Spring(response: 0.34, dampingRatio: 0.78)
    private static let plantSpring = Spring(response: 0.38, dampingRatio: 0.7)
    private static let returnSpring = Spring(response: 0.3, dampingRatio: 0.85)
    private static let turnSpring = Spring(response: 0.32, dampingRatio: 0.72)
    private static let easeIn = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.4, y: 0),
                                                 endControlPoint: UnitPoint(x: 1, y: 1))
    private static let sinkCurve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.55, y: 0),
                                                    endControlPoint: UnitPoint(x: 1, y: 0.45))
    private static let pluckOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0, y: 0),
                                                   endControlPoint: UnitPoint(x: 0.58, y: 1))

    /// 0...1 of the way through `start ..< end` at `time`.
    private static func phase(_ time: Double, _ start: Double, _ end: Double) -> Double {
        min(1, max(0, (time - start) / (end - start)))
    }

    /// Enter: scale 0.2 → 1 on the spring, opacity 0 → 1 over the first 120 ms.
    private static func sprout(_ time: Double) -> MarkerBeatFrame {
        var frame = MarkerBeatFrame()
        frame.scale = 0.2 + 0.8 * enterSpring.value(target: 1.0, time: time)
        frame.opacity = phase(time, 0, 0.12)
        return frame
    }

    /// Leave: scale 1 → 0.85 and opacity 1 → 0, 200 ms ease-in.
    private static func fade(_ time: Double) -> MarkerBeatFrame {
        let eased = easeIn.value(at: phase(time, 0, 0.2))
        var frame = MarkerBeatFrame()
        frame.scale = 1 - 0.15 * eased
        frame.opacity = 1 - eased
        return frame
    }

    /// Expire: sinks to 0.15 over 320 ms, fading from 100 ms, into a soil
    /// ring spreading 8 → 32 pt.
    private static func sink(_ time: Double) -> MarkerBeatFrame {
        let progress = phase(time, 0, 0.32)
        var frame = MarkerBeatFrame()
        frame.scale = 1 - 0.85 * sinkCurve.value(at: progress)
        frame.opacity = 1 - phase(time, 0.1, 0.32)
        frame.ringWidth = 8 + 24 * progress
        frame.ringOpacity = 0.35 * (1 - progress)
        return frame
    }

    /// Yours: the seed drops 14 pt (0–140 ms), the ring spreads 10 → 40 pt
    /// (140–560 ms), the marker sprouts from 180 ms to its 1.06 peak and rests.
    private static func planted(_ time: Double) -> MarkerBeatFrame {
        var frame = soilRing(time - 0.14, width: 0.42)
        frame.seedY = -14 * (1 - easeIn.value(at: phase(time, 0, 0.14)))
        frame.seedOpacity = 1 - phase(time, 0.18, 0.26)
        let grown = time - 0.18
        frame.scale = grown > 0 ? peaked(plantSpring.value(target: 1.0, time: grown)) : 0
        frame.opacity = phase(time, 0.18, 0.3)
        return frame
    }

    /// The plant spring overshoots 1 by 4.6 %; the board's peak is 1.06, so
    /// only the overshoot is stretched to reach it (exp(-ζπ/√(1-ζ²)) at ζ 0.7).
    private static func peaked(_ value: Double) -> CGFloat {
        let overshoot = exp(-0.7 * .pi / (1 - 0.49).squareRoot())
        return value > 1 ? 1 + (value - 1) * 0.06 / overshoot : value
    }

    /// The reveal (07d): the marker gathers 1 → 0.94 (0–100 ms) while the
    /// mystery face turns edge-on (100–200 ms); then the artwork turns in on
    /// a spring as the marker rises 0.96 → 1.04 → 1. Under it the planting
    /// ring at half strength, 10 → 42 pt over 420 ms.
    private static func reveal(_ time: Double) -> MarkerBeatFrame {
        var frame = MarkerBeatFrame()
        let turned = time - 0.2
        let spring = turned > 0 ? turnSpring.value(target: 1.0, time: turned) : 0
        if time < 0.1 {
            frame.scale = 1 - 0.06 * easeIn.value(at: phase(time, 0, 0.1))
        } else if turned < 0 {
            frame.scale = 0.94 + 0.02 * phase(time, 0.1, 0.2)
        } else {
            frame.scale = turnPeaked(spring)
        }
        frame.face = FaceTurn(mysteryScaleX: 1 - easeIn.value(at: phase(time, 0.1, 0.2)),
                              artworkScaleX: min(1, max(0, spring)))
        let ring = phase(time, 0, 0.42)
        frame.ringWidth = 10 + 32 * UnitCurve.easeOut.value(at: ring)
        frame.ringOpacity = 0.3 * (1 - UnitCurve.easeOut.value(at: ring))
        return frame
    }

    /// 0.96 → 1 on the turn spring, its overshoot stretched to the board's
    /// 1.04 peak (as `peaked` does for the plant).
    private static func turnPeaked(_ value: Double) -> CGFloat {
        let overshoot = exp(-0.72 * .pi / (1 - 0.72 * 0.72).squareRoot())
        return value > 1 ? 1 + (value - 1) * 0.04 / overshoot : 0.96 + 0.04 * value
    }

    /// Someone else's: the ring first, then the normal sprout from 180 ms.
    private static func plantedLive(_ time: Double) -> MarkerBeatFrame {
        var frame = soilRing(time, width: 0.42)
        let sprouting = sprout(max(0, time - 0.18))
        frame.scale = sprouting.scale
        frame.opacity = time < 0.18 ? 0 : sprouting.opacity
        return frame
    }

    /// The planting ring: 1.5 pt, 10 → 40 pt wide, 0.6 → 0 ease-out.
    private static func soilRing(_ time: Double, width duration: Double) -> MarkerBeatFrame {
        var frame = MarkerBeatFrame()
        guard time >= 0 else { return frame }
        let progress = phase(time, 0, duration)
        frame.ringWidth = 10 + 30 * progress
        frame.ringOpacity = 0.6 * (1 - UnitCurve.easeOut.value(at: progress))
        return frame
    }

    /// The pluck: up 5 pt and +4 % in 120 ms, then a spring back. A collect
    /// then grows the reward sprout out of the terminal (420–900 ms).
    private static func pluck(_ time: Double, reward: Bool) -> MarkerBeatFrame {
        let raised = time < 0.12 ? pluckOut.value(at: phase(time, 0, 0.12))
            : 1 - returnSpring.value(target: 1.0, time: time - 0.12)
        var frame = MarkerBeatFrame()
        frame.lift = -5 * raised
        frame.scale = 1 + 0.04 * raised
        guard reward, time >= 0.42 else { return frame }
        frame.sproutGrowth = UnitCurve.easeOut.value(at: phase(time, 0.42, 0.6))
        frame.sproutRise = 10 * UnitCurve.easeIn.value(at: phase(time, 0.42, 0.9))
        frame.sproutOpacity = 1 - phase(time, 0.6, 0.9)
        return frame
    }
}
