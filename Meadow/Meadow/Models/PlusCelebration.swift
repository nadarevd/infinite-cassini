import Foundation
import CoreGraphics

/// The Meadow+ subscribe moment (Figma `Meadow/Meadow+` · 04 Bloom): a meadow
/// grows, the badge rises out of it with one specular sweep and lands on the
/// avatar, then on the name row. Every frame is a pure function of time, so
/// the view only draws and the tests can pin the beats.
enum PlusCelebration {
    enum Variant: String, CaseIterable, Identifiable, Sendable {
        /// Meadow+ subscribe or trial start: the rosette.
        case member
        /// A beta user's first look at their badge: the trophy.
        case founding

        var id: String { rawValue }
        var title: String { self == .member ? "Meadow+" : "Founding" }
        var asset: String { self == .member ? "PlusBadge/MeadowPlusBadge" : "PlusBadge/FoundingBadge" }
        /// The art once landed (avatar and name row): the trophy's laurels and
        /// plinth turn to mush below 32 pt, so it lands as the Figma Name row
        /// variant (550:61), drawn for small sizes.
        var landedAsset: String { self == .member ? asset : "PlusBadge/FoundingBadgeSmall" }
        /// The trophy's art fills less of its square than the coin's (and sits
        /// low in it), so in flight it read smaller and off the coin's path.
        /// Scale and nudge it so both fly at the same visual size and centre.
        var flightArtScale: Double { self == .member ? 1 : 1.15 }
        /// Vertical nudge, as a fraction of the badge's side.
        var flightArtOffset: Double { self == .member ? 0 : -0.03 }
        var announcement: String {
            self == .member ? "You're a Meadow+ member" : "You're a Meadow+ member. Founding badge added."
        }
    }

    // The storyboard's beats, in seconds.
    static let duration = 1.4
    /// A tap skips to the end only after this, so the moment is never lost to a stray touch.
    static let skippableAfter = 0.4
    static let growEnd = 0.55
    static let riseStart = 0.4
    static let riseEnd = 0.9
    static let sweepStart = 0.72
    static let sweepEnd = 1.05
    static let flyStart = 1.0
    /// The badge touches the avatar here: the success tap.
    static let landAvatar = 1.25
    /// …then the small badge settles on the name row.
    static let landName = duration
    static let reducedFade = 0.4

    /// How far each meadow row has grown, back row first (0…1, overshooting a little).
    static func growth(row: Int, of rows: Int, at time: Double) -> Double {
        let start = Double(row) / Double(max(1, rows)) * 0.18
        return backOut(progress(time, from: start, to: start + 0.37))
    }

    /// The badge's pose: 0 below the meadow, 1 at centre stage, then a
    /// flight factor 0…1 from centre stage to the avatar slot.
    struct BadgePose: Equatable {
        var rise: Double
        var flight: Double
        /// The highlight band's position across the badge, 0…1; nil when not sweeping.
        var sweep: Double?
        /// The name row's small badge.
        var nameBadge: Double
    }

    static func badge(at time: Double) -> BadgePose {
        let sweeping = time >= sweepStart && time <= sweepEnd
        let sweep = sweeping ? easeInOut(progress(time, from: sweepStart, to: sweepEnd)) : nil
        return BadgePose(rise: backOut(progress(time, from: riseStart, to: riseEnd)),
                         flight: easeInOut(progress(time, from: flyStart, to: landAvatar)),
                         sweep: sweep,
                         nameBadge: backOut(progress(time, from: landAvatar, to: landName)))
    }

    /// Where a tap lands the moment: before `skippableAfter` it is ignored.
    static func skip(at time: Double) -> Double? {
        time >= skippableAfter && time < duration ? duration : nil
    }

    /// Where the badge is along its flight from centre stage to the avatar
    /// slot. It arcs out to the right through `bow` (a quadratic Bézier
    /// control point), so it never crosses the name row below the avatar.
    static func flightPoint(from start: CGPoint, bow: CGPoint, to end: CGPoint, _ amount: Double) -> CGPoint {
        let rest = 1 - amount
        let (from, pull, onto) = (rest * rest, 2 * rest * amount, amount * amount)
        return CGPoint(x: from * start.x + pull * bow.x + onto * end.x,
                       y: from * start.y + pull * bow.y + onto * end.y)
    }

    /// One meadow tuft's look: seeded by its row and column, so every run (and
    /// every frame) draws the same meadow, without the visible columns a
    /// fixed step and one tuft drawing gave.
    struct Tuft: Equatable {
        /// Multiplies the row's scale.
        var scale: Double
        /// Lean, in degrees, before the sway.
        var rotation: Double
        /// Horizontal offset, as a fraction of the row's step.
        var jitter: Double
        var mirrored: Bool
        /// A blade left out, for a different silhouette; nil draws them all.
        var omittedBlade: Int?
    }

    static func tuft(row: Int, column: Int, blades: Int) -> Tuft {
        var state = UInt64(truncatingIfNeeded: row &* 7919 &+ column &* 104_729 &+ 1)
        func next() -> Double {
            // SplitMix64: cheap, deterministic, and well spread for neighbouring seeds.
            state &+= 0x9E37_79B9_7F4A_7C15
            var mixed = state
            mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
            mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
            mixed ^= mixed >> 31
            return Double(mixed >> 11) / Double(1 << 53)
        }
        let scale = 0.78 + next() * 0.44
        let rotation = (next() - 0.5) * 14
        let jitter = (next() - 0.5) * 0.7
        let mirrored = next() < 0.5
        let pick = Int(next() * Double(blades + 2))
        return Tuft(scale: scale, rotation: rotation, jitter: jitter, mirrored: mirrored,
                    omittedBlade: pick < blades ? pick : nil)
    }

    static func isFinished(_ time: Double) -> Bool { time >= duration }

    // MARK: - Curves

    static func progress(_ time: Double, from start: Double, to end: Double) -> Double {
        min(1, max(0, (time - start) / (end - start)))
    }

    static func easeInOut(_ value: Double) -> Double {
        value < 0.5 ? 2 * value * value : 1 - pow(-2 * value + 2, 2) / 2
    }

    /// Ease out with a small overshoot that settles exactly on 1.
    static func backOut(_ value: Double) -> Double {
        // Exact at the ends: the badge is hidden while its rise is exactly 0.
        guard value > 0 else { return 0 }
        guard value < 1 else { return 1 }
        let overshoot = 1.2
        return 1 + (overshoot + 1) * pow(value - 1, 3) + overshoot * pow(value - 1, 2)
    }
}

/// Plays once per Apple ID and variant. Not wired to purchases yet; the
/// purchase path asks `shouldPlay` and calls `markPlayed` when it does.
struct PlusCelebrationLedger {
    var defaults: UserDefaults = .standard
    private let key = "meadow.plusCelebration.played"

    func shouldPlay(_ variant: PlusCelebration.Variant, appleID: String) -> Bool {
        !played.contains(Self.entry(variant, appleID))
    }

    func markPlayed(_ variant: PlusCelebration.Variant, appleID: String) {
        defaults.set(Array(played.union([Self.entry(variant, appleID)])), forKey: key)
    }

    private var played: Set<String> { Set(defaults.stringArray(forKey: key) ?? []) }
    private static func entry(_ variant: PlusCelebration.Variant, _ appleID: String) -> String {
        "\(variant.rawValue):\(appleID)"
    }
}
