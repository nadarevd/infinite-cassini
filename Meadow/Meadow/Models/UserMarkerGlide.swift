import Foundation
import CoreLocation

/// Where the blue "you" dot is drawn, gliding from fix to fix.
///
/// GPS reports every second or few, and the dot used to jump to each fix.
/// Now it moves in a straight line from wherever it is drawn to the new fix,
/// over about the gap between fixes, so a walk reads as one continuous glide
/// (owner, 1.2.4: "like Pokemon Go"). This type says which move to make;
/// `position(at:)` is the same straight line, for knowing where the dot is
/// mid-glide. The view draws it as a clock-driven offset (`DotGlide`), since
/// MapKit ignores animation durations on annotation coordinates.
///
/// Purely cosmetic. Planting, collecting and every distance check keep
/// reading the true fix from `LocationService`.
struct UserMarkerGlide {
    /// Shortest and longest glide. Under 0.3 s a glide is a twitch. On foot
    /// iOS reports a fix every 5 m, about every 3.5 s at a walk, so a 2 s cap
    /// left the dot still for a second or more between fixes; 4 s covers a
    /// walk while trailing the true fix by a few metres at most.
    static let durationRange: ClosedRange<TimeInterval> = 0.3...4
    /// A jump this far (metres) is a new place, not a step: the dot goes
    /// straight there instead of sliding across the map.
    static let snapDistance: CLLocationDistance = 150

    enum Move: Equatable {
        /// Draw it at the fix now, without animation.
        case snap
        /// Glide there in a straight line over this many seconds.
        case glide(TimeInterval)

        var duration: TimeInterval {
            switch self {
            case .snap: 0
            case .glide(let seconds): seconds
            }
        }
    }

    private(set) var from: CLLocationCoordinate2D?
    private(set) var to: CLLocationCoordinate2D?
    private(set) var startedAt = Date.distantPast
    private(set) var duration: TimeInterval = 0
    private var lastFixAt: Date?

    /// Draws the dot at `coordinate` with no glide: the first fix, or the map
    /// coming back on screen.
    mutating func place(_ coordinate: CLLocationCoordinate2D, at now: Date) {
        from = coordinate
        to = coordinate
        startedAt = now
        duration = 0
        lastFixAt = now
    }

    /// Location went away; the next fix is a first fix again.
    mutating func reset() {
        self = UserMarkerGlide()
    }

    /// A new fix arrived at `now`. Starts the glide from wherever the dot is
    /// drawn and says how the view should move it.
    mutating func fix(_ coordinate: CLLocationCoordinate2D, at now: Date, reduceMotion: Bool) -> Move {
        let shown = position(at: now)
        let gap = lastFixAt.map { now.timeIntervalSince($0) }
        lastFixAt = now
        guard let shown, let gap, !reduceMotion,
              Self.metres(from: shown, to: coordinate) <= Self.snapDistance else {
            from = coordinate
            to = coordinate
            startedAt = now
            duration = 0
            return .snap
        }
        let seconds = min(max(gap, Self.durationRange.lowerBound), Self.durationRange.upperBound)
        from = shown
        to = coordinate
        startedAt = now
        duration = seconds
        return .glide(seconds)
    }

    /// Where the dot is drawn at `now`, on the straight line of the current
    /// glide. Nil before the first fix.
    func position(at now: Date) -> CLLocationCoordinate2D? {
        guard let from, let to else { return nil }
        guard duration > 0 else { return to }
        let t = max(now.timeIntervalSince(startedAt) / duration, 0)
        // Exactly the fix once the glide is over, not a float's hair off it.
        guard t < 1 else { return to }
        return CLLocationCoordinate2D(latitude: from.latitude + (to.latitude - from.latitude) * t,
                                      longitude: from.longitude + (to.longitude - from.longitude) * t)
    }

    static func metres(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> CLLocationDistance {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }
}

/// How long the Locate button's flight back to the person takes: one
/// unbroken ease, quick next door and never more than 1.6 s across a city.
enum RecenterFlight {
    static let durationRange: ClosedRange<TimeInterval> = 0.6...1.6

    /// Seconds for a flight of `metres`, or a middling flight when where the
    /// camera is now is unknown. Grows with the log of the distance, so a
    /// block and a suburb do not feel ten times apart.
    static func duration(metres: CLLocationDistance?) -> TimeInterval {
        guard let metres else { return 1 }
        let seconds = 0.6 + 0.3 * log10(max(metres, 100) / 100)
        return min(max(seconds, durationRange.lowerBound), durationRange.upperBound)
    }

    /// The camera stopped within this many metres of the flight's target:
    /// it landed.
    static let landingTolerance: CLLocationDistance = 10
}
