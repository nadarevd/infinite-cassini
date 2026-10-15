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
