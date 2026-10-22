import Foundation
import CoreLocation

/// The map's seed compass (Figma `Meadow/Map Engagement` · 03, v2): a 44 pt
/// glass circle under Locate whose green tip points at the nearest seed.
///
/// Everything it decides lives here, so the view only draws.
enum SeedCompass {
    enum State: Equatable {
        /// The tip points `bearing`; the centre reads `distanceText`.
        case pointing(NearestSeed)
        /// A seed is collectable where you stand: tap collects it.
        case inRange(Seed)
        /// No uncollected seed known anywhere, or not asked yet. Tip rests north, dimmed.
        case noSeeds
        /// Just collected the seed it pointed at; waiting for the next
        /// answer. Drawn like `noSeeds`, with the centre dot breathing.
        case searching
        /// Without a location there is nothing to point from. Tap opens Settings.
        case locationOff

        static func == (lhs: State, rhs: State) -> Bool {
            switch (lhs, rhs) {
            case (.pointing(let left), .pointing(let right)): left == right
            case (.inRange(let left), .inRange(let right)): left.id == right.id
            case (.noSeeds, .noSeeds), (.searching, .searching), (.locationOff, .locationOff): true
            default: false
            }
        }
    }

    /// Which state the compass shows. A collectable seed wins; then a seed
    /// already on the map (its spot is drawn anyway, so pointing at it gives
    /// nothing away); then the server's coarse answer.
    static func state(hasLocation: Bool, collectable: Seed?, nearestOnMap: NearestSeed?,
                      hint: NearestSeedHint) -> State {
        guard hasLocation else { return .locationOff }
        if let collectable { return .inRange(collectable) }
        if let nearestOnMap { return .pointing(nearestOnMap) }
        switch hint {
        case .seed(let nearest): return .pointing(nearest)
        case .searching: return .searching
        case .unknown, .nothingNearby: return .noSeeds
        }
    }

    /// What the map's own seeds give the compass. Only seeds you could still
    /// go and collect count: collected, your own and expired seeds stay on
    /// the map (collected ones at half opacity) but are skipped, the same
    /// rule `nearest_seed` applies on the server, so both picks agree.
    static func onMap(_ seeds: [Seed], from here: CLLocationCoordinate2D, viewer: UUID,
                      now: Date = .now) -> (collectable: Seed?, nearest: NearestSeed?) {
        let reaches = seeds.map { (seed: $0, reach: $0.reach(from: here, viewer: viewer, now: now)) }
        let collectable = reaches.first { $0.reach.isCollectable }?.seed
        let nearest = reaches
            .compactMap { pair in pair.reach.distance.map { (seed: pair.seed, metres: $0) } }
            .min { $0.metres < $1.metres }
            .map { NearestSeed.coarsened(metres: $0.metres,
                                         azimuth: CompassPoint.azimuth(from: here, to: $0.seed.coordinate)) }
        return (collectable, nearest)
    }

    /// Whether the compass needs the server's answer: nothing on the map is
    /// still worth walking to. Asking only when the map was *empty* left a
    /// map of collected seeds with no answer, or with a stale one pointing
    /// at a seed already collected.
    static func needsHint(_ seeds: [Seed], viewer: UUID, now: Date = .now) -> Bool {
        seeds.allSatisfy { $0.reach(from: nil, viewer: viewer, now: now).isSettled }
    }

    /// Degrees the needle turns on screen: the bearing measured from the
    /// map's up, which is `heading` degrees east of north.
    static func needleAngle(bearing: Double, heading: Double) -> Double {
        normalised(bearing - heading)
    }

    /// The value to animate to from `current` (unwrapped, any size) so the
    /// needle turns the short way: 315 → 0 is +45, never −315.
    static func unwrapped(_ target: Double, from current: Double) -> Double {
        var delta = normalised(target - current)
        if delta > 180 { delta -= 360 }
        return current + delta
    }

    /// One frame of the needle chasing its target: an exponential ease
    /// (time constant `timeConstant` s) along the short way round, so a
    /// steady turn of the map is followed without lag steps and a new target
    /// mid-turn bends the motion instead of restarting it. `current` stays
    /// unwrapped; it snaps once within `settle` degrees. `elapsed` is clamped
    /// so a long pause (the timeline sleeps while settled) cannot overshoot.
    static func approach(_ current: Double, toward target: Double, elapsed: Double,
                         timeConstant: Double = 0.12, settle: Double = 0.1) -> Double {
        let goal = unwrapped(target, from: current)
        let step = min(max(elapsed, 0), 0.05)
        let next = current + (goal - current) * (1 - exp(-step / timeConstant))
        return abs(goal - next) < settle ? goal : next
    }

    /// Whether the needle at `angle` (unwrapped) already shows `target`.
    static func isSettled(_ angle: Double, at target: Double, settle: Double = 0.1) -> Bool {
        abs(unwrapped(target, from: angle) - angle) < settle
    }

    /// 0 ..< 360.
    static func normalised(_ degrees: Double) -> Double {
        let value = degrees.truncatingRemainder(dividingBy: 360)
        return value < 0 ? value + 360 : value
    }

    // MARK: - VoiceOver (board 03, Accessibility)

    struct Speech: Equatable {
        var label: String
        var value: String
        var hint: String?
    }

    static func speech(for state: State, locale: Locale = .current) -> Speech {
        switch state {
        case .pointing(let nearest):
            // "metres" spelled out: VoiceOver reads "400 m" as "400 m".
            let distance = nearest.distanceMeters < 1_000
                ? "\(nearest.distanceMeters) metres"
                : nearest.distanceText(locale: locale)
                    .replacingOccurrences(of: " km", with: " kilometres")
            return Speech(label: "Nearest seed", value: "\(distance), \(nearest.bearing.name)",
                          hint: "Shows you and the seed's area on the map")
        case .inRange:
            return Speech(label: "Seed in range", value: "Collect", hint: "Collects it")
        case .noSeeds:
            return Speech(label: "Nearest seed", value: "None known nearby", hint: nil)
        case .searching:
            return Speech(label: "Nearest seed", value: "Looking for the next seed", hint: nil)
        case .locationOff:
            return Speech(label: "Nearest seed", value: "Location is off", hint: "Opens Settings")
        }
    }

    // MARK: - Tap: frame you and the area

    /// Where the compass tap points the camera when there is no area (a
    /// server without 033): the coarse spot `distance` along `bearing`.
    static func coarseTarget(from origin: CLLocationCoordinate2D, nearest: NearestSeed) -> CLLocationCoordinate2D {
        let radians = nearest.bearing.degrees * .pi / 180
        let metres = Double(nearest.distanceMeters)
        let north = cos(radians) * metres, east = sin(radians) * metres
        return CLLocationCoordinate2D(
            latitude: origin.latitude + north / 111_320,
            longitude: origin.longitude + east / (111_320 * max(cos(origin.latitude * .pi / 180), 0.01)))
    }

    /// The camera that shows `user` and the circle (`target`, `radius`) with
    /// `padding` points to spare, keeping `heading`.
    ///
    /// Distance scales with metres per point: `metersPerPoint` was measured at
    /// `currentDistance`, so the distance for the needed scale follows.
    static func framing(user: CLLocationCoordinate2D, target: CLLocationCoordinate2D, radius: Double,
                        heading: Double, viewSize: CGSize, padding: CGFloat,
                        currentDistance: Double, metersPerPoint: Double)
        -> (center: CLLocationCoordinate2D, distance: Double) {
        let center = CLLocationCoordinate2D(latitude: (user.latitude + target.latitude) / 2,
                                            longitude: (user.longitude + target.longitude) / 2)
        let north = (target.latitude - user.latitude) * 111_320
        let east = (target.longitude - user.longitude) * 111_320 * cos(center.latitude * .pi / 180)
        // Into screen axes: the map's up is `heading` east of north.
        let turn = heading * .pi / 180
        let across = abs(east * cos(turn) - north * sin(turn)) + 2 * radius
        let down = abs(east * sin(turn) + north * cos(turn)) + 2 * radius
        let usableWidth = max(Double(viewSize.width - 2 * padding), 1)
        let usableHeight = max(Double(viewSize.height - 2 * padding), 1)
        let neededPerPoint = max(across / usableWidth, down / usableHeight)
        let distance = currentDistance * neededPerPoint / max(metersPerPoint, 0.0001)
        // Up to 2,000 km: the nearest seed can be any distance away (035).
        return (center, min(max(distance, 300), 2_000_000))
    }
}

/// The one-time line that introduces the compass, once per account.
enum SeedCompassIntro {
    static let text = "The compass points to the nearest seed. Tap it to see where."

    static func key(for userID: UUID?) -> String {
        "meadow.compassIntro.\(userID?.uuidString ?? "guest")"
    }

    static func shouldShow(for userID: UUID?, defaults: UserDefaults = .standard) -> Bool {
        !defaults.bool(forKey: key(for: userID))
    }

    static func markShown(for userID: UUID?, defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key(for: userID))
    }
}
