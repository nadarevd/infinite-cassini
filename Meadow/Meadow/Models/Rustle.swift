import SwiftUI

/// The rustle (Figma `Meadow/Map Engagement` · 04–06): a few grass tufts
/// over the area the nearest seed is in, and now and then a gust through one.
///
/// Timing, cadence and placement are plain values here so they can be tested;
/// `RustleTuftView` only draws a pose.
enum Rustle {
    // MARK: - Cadence (owner, 0.3.0)

    /// A cycle every 6–10 s while the area is on the map, with no session cap.
    /// The board's 25–40 s, max 6, was turned down by the owner.
    static let interval: ClosedRange<Double> = 6...10

    static func nextDelay<G: RandomNumberGenerator>(using generator: inout G) -> Double {
        Double.random(in: interval, using: &generator)
    }

    /// Gusts never start while the map moves, under a sheet, in Low Power
    /// Mode or in the background.
    static func mayStart(cameraSettled: Bool, covered: Bool, lowPower: Bool, scenePhase: ScenePhase) -> Bool {
        cameraSettled && !covered && !lowPower && scenePhase == .active
    }

    /// How long the camera must be still before gusts resume (board 06).
    static let settleTime: Double = 1.5
    /// The first gust after Explore appears.
    static let firstDelay: Double = 1.2

    /// With many patches (`RustlePatches`), each starts somewhere inside one
    /// interval, so their 6–10 s cadences never gust in step. The nearest
    /// patch keeps the single patch's first gust.
    static func firstDelay<G: RandomNumberGenerator>(isNearest: Bool, using generator: inout G) -> Double {
        isNearest ? firstDelay : firstDelay + Double.random(in: 0..<interval.upperBound, using: &generator)
    }

    /// Tufts take turns: each cycle the next one leads.
    static func nextTurn(after turn: Int, tuftCount: Int) -> Int {
        tuftCount > 0 ? (turn + 1) % tuftCount : 0
    }

    /// One tuft's part in a cycle.
    struct Gust: Equatable {
        var delay: Double
        var amplitude: Double
        var leaves: Int
    }

    /// A cycle (board 06, "Turn-taking across the patch"): the leader gusts in
    /// full with all its leaves; each other tuft follows 0.6–1.2 s later at
    /// amplitude 0.6–0.8 with 0–1 leaf, or sits out. Never all on one frame.
    static func cycle<G: RandomNumberGenerator>(leader: Int, tuftCount: Int, zoom: Zoom,
                                                using generator: inout G) -> [Int: Gust] {
        var gusts = [leader: Gust(delay: 0, amplitude: 1, leaves: zoom.leafCount)]
        for index in 0..<tuftCount where index != leader && Bool.random(using: &generator) {
            gusts[index] = Gust(delay: Double.random(in: 0.6...1.2, using: &generator),
                                amplitude: Double.random(in: 0.6...0.8, using: &generator),
                                leaves: zoom == .street ? Int.random(in: 0...1, using: &generator) : 0)
        }
        return gusts
    }

    // MARK: - Zoom ladder

    enum Zoom: Equatable {
        /// ≤ 800 m of map across the screen: full tufts with three leaves.
        case street
        /// ≤ 3 km: smaller tufts, one leaf.
        case neighbourhood
        /// Further out: one 20 pt sprig, a single sway, no leaves.
        case far

        init(spanMeters: Double) {
            switch spanMeters {
            case ...800: self = .street
            case ...3_000: self = .neighbourhood
            default: self = .far
            }
        }

        /// Width of one tuft in points. The owner asked for ~44 pt at street zoom.
        var tuftWidth: CGFloat {
            switch self {
            case .street: 44
            case .neighbourhood: 32
            case .far: 20
            }
        }

        var tuftCount: Int { self == .far ? 1 : 3 }
        /// Which loose leaves (A, B, C) a tuft carries.
        var leafCount: Int {
            switch self {
            case .street: 3
            case .neighbourhood: 1
            case .far: 0
            }
        }
    }

    // MARK: - Placement

    /// A random point in the unit disc, uniform by area. Scaled by the area's
    /// radius on screen, it never lands outside the cell, and a new one each
    /// cycle means the tufts cannot be averaged into the seed's spot.
    static func randomPoint<G: RandomNumberGenerator>(using generator: inout G) -> CGPoint {
        let radius = sqrt(Double.random(in: 0...1, using: &generator))
        let angle = Double.random(in: 0..<(2 * .pi), using: &generator)
        return CGPoint(x: radius * cos(angle), y: radius * sin(angle))
    }

    /// Tufts stay inside 60% of the area (board 06), re-rolled whenever the
    /// area comes back on screen.
    static let placementFraction = 0.6

    // MARK: - Choreography (board 06, "One gust, 2.4 seconds, then still")

    /// A whole cycle: the gust, the leaves fading, and the 300 ms cross-fade
    /// that puts fresh leaves back on the tuft.
    static let cycleDuration: Double = 2.9
    /// The far sprig's single sway.
    static let farDuration: Double = 0.6
    /// Reduce Motion: 300 ms to the leaves-lifting pose and 300 ms back.
    static let reducedDuration: Double = 0.6

    /// One keyframe: at `time` seconds the value is `value`, reached from the
    /// previous key along `curve`.
    struct Key {
        var time: Double
        var value: Double
        var curve: UnitCurve = .easeInOut
    }

    /// Value of a track at `time`, holding the first and last keys outside it.
    static func sample(_ keys: [Key], at time: Double) -> Double {
        guard let first = keys.first else { return 0 }
        if time <= first.time { return first.value }
        for (previous, next) in zip(keys, keys.dropFirst()) where time <= next.time {
            let span = next.time - previous.time
            let progress = span > 0 ? (time - previous.time) / span : 1
            return previous.value + (next.value - previous.value) * next.curve.value(at: progress)
        }
        return keys.last?.value ?? 0
    }

    static let easeIn = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.42, y: 0), endControlPoint: UnitPoint(x: 1, y: 1))
    /// `Meadow.Motion.enter`'s curve: a fast push.
    static let enter = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.23, y: 1), endControlPoint: UnitPoint(x: 0.32, y: 1))
    static let easeOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0, y: 0), endControlPoint: UnitPoint(x: 0.58, y: 1))

    /// The front layer's sway in degrees for amplitude 1. Later layers run
    /// the same keys late and at their own amplitude. The tail (counter-sway
    /// to rest) is the board's spring, written out as its keys.
    static let sway: [Key] = [
        Key(time: 0.20, value: 0),
        Key(time: 0.38, value: 5, curve: easeIn),
        Key(time: 0.72, value: -20, curve: enter),
        Key(time: 1.10, value: 9),
        Key(time: 1.50, value: -5),
        Key(time: 1.90, value: 1.5),
        Key(time: 2.60, value: 0)
    ]

    /// Degrees for a blade with amplitude `amplitude` that starts `delay` late.
    static func bladeAngle(at time: Double, amplitude: Double, delay: Double) -> Double {
        sample(sway, at: time - delay) * amplitude
    }

    /// A loose leaf's flight: offset in points (tuft space), turn, opacity.
    struct LeafPose: Equatable {
        var offset: CGSize = .zero
        var degrees: Double = 0
        var opacity: Double = 1
    }

    /// One loose leaf's path: four keys after it lets go at `start`.
    struct LeafFlight {
        var start: Double
        var points: [CGPoint]
        var degrees: [Double]
        var opacities: [Double]
        var times: [Double]
        /// Leaf C hides at rest and appears at the sway peak.
        var hiddenAtRest = false
    }

    static let leafFlights: [LeafFlight] = [
        // A: up and left in a soft S.
        LeafFlight(start: 0.72,
                   points: [CGPoint(x: 2, y: -4), CGPoint(x: -7, y: -18), CGPoint(x: -13, y: -34), CGPoint(x: -19, y: -48)],
                   degrees: [-16, 40, 100, 160], opacities: [1, 1, 0.9, 0], times: [0, 0.38, 0.88, 1.68]),
        // B: mirrored, 80 ms later.
        LeafFlight(start: 0.80,
                   points: [CGPoint(x: 5, y: -5), CGPoint(x: 11, y: -20), CGPoint(x: 17, y: -36), CGPoint(x: 21, y: -50)],
                   degrees: [-22, -60, -110, -160], opacities: [1, 1, 0.9, 0], times: [0, 0.38, 0.88, 1.68]),
        // C: straight up with a full 200° tumble, 140 ms later.
        LeafFlight(start: 0.86,
                   points: [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: -14), CGPoint(x: 0, y: -30), CGPoint(x: 0, y: -46)],
                   degrees: [0, 60, 130, 200], opacities: [0, 1, 0.8, 0], times: [0, 0.38, 0.88, 1.68],
                   hiddenAtRest: true)
    ]

    /// When fresh leaves fade back onto the tuft: after the loose ones are
    /// gone, never while they are still in the air.
    static let leafReturn: ClosedRange<Double> = 2.6...2.9

    static func leafPose(_ flight: LeafFlight, at time: Double) -> LeafPose {
        let restOpacity: Double = flight.hiddenAtRest ? 0 : 1
        // Riding the tuft before it lets go.
        if time < flight.start {
            let lift = sample([Key(time: 0.38, value: 0), Key(time: flight.start, value: 1)], at: time)
            let first = flight.points[0]
            return LeafPose(offset: CGSize(width: Double(first.x) * lift, height: Double(first.y) * lift),
                            degrees: flight.degrees[0] * lift, opacity: restOpacity)
        }
        if time >= leafReturn.lowerBound {
            let back = (time - leafReturn.lowerBound) / (leafReturn.upperBound - leafReturn.lowerBound)
            return LeafPose(opacity: restOpacity * min(back, 1))
        }
        let local = time - flight.start
        func track(_ values: [Double]) -> [Key] {
            zip(flight.times, values).map { Key(time: $0, value: $1, curve: easeOut) }
        }
        let across: [Double] = flight.points.map { Double($0.x) }
        let down: [Double] = flight.points.map { Double($0.y) }
        return LeafPose(offset: CGSize(width: sample(track(across), at: local), height: sample(track(down), at: local)),
                        degrees: sample(track(flight.degrees), at: local),
                        opacity: sample(track(flight.opacities), at: local))
    }

    /// The far sprig: Rest → Sway → Rest in 600 ms.
    static func farAngle(at time: Double) -> Double {
        guard time > 0, time < farDuration else { return 0 }
        return 16 * sin(time / farDuration * .pi)
    }

    /// Reduce Motion: how far into the leaves-lifting pose, 0...1...0.
    static func reducedMix(at time: Double) -> Double {
        let half = reducedDuration / 2
        guard time > 0, time < reducedDuration else { return 0 }
        return time < half ? time / half : (reducedDuration - time) / half
    }

    /// The pose Reduce Motion fades to: the board's "Leaves lifting" frame.
    static let liftingTime: Double = 1.2
}
