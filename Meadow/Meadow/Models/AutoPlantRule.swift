import Foundation
import CoreLocation

/// Whether the song the Music app is playing should be planted where you are,
/// without you asking each time. The owner's rules, in one place.
///
/// Pure: every input is passed in, so each rule is checked in
/// `AutoPlantRuleTests` without a phone, a Music app or a walk.
enum AutoPlantRule {

    /// A song counts as heard after this long, or after half of it if that
    /// comes first. Songs this short or shorter are never planted.
    static let minimumListen: TimeInterval = 30
    /// Scrubbing back this little is still the same play. More is a replay.
    static let replayTolerance: TimeInterval = 5

    /// What the Music app is playing, read at one moment.
    struct Listening: Equatable {
        /// Nil for a library-only song, which has no catalogue entry to plant.
        var storeID: String?
        var title: String
        var artist: String
        var isPlaying: Bool
        var elapsed: TimeInterval
        var duration: TimeInterval
    }

    /// A circle around home where nothing is ever planted, so a trail of
    /// seeds cannot lead anybody to your door.
    struct HomeZone: Codable, Equatable {
        static let defaultRadius: CLLocationDistance = 200

        var latitude: Double
        var longitude: Double
        var radius: CLLocationDistance = defaultRadius

        func contains(_ coordinate: CLLocationCoordinate2D) -> Bool {
            CLLocation(latitude: latitude, longitude: longitude)
                .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)) <= radius
        }
    }

    /// The play last handled: its song, and the furthest point heard into it.
    /// Playback going back past that point is the song starting again.
    struct Play: Equatable {
        var storeID: String
        var elapsed: TimeInterval
    }

    enum Skip: Equatable {
        case noStoreID
        case alreadyHandled
        case notPlaying
        case tooShort
        case notYet
        case noLocation
        /// Home is not set yet. Seeds are public, so nothing is planted until
        /// there is a zone that keeps them away from where you live.
        case noHome
        case atHome
        case plantedNearby
    }

    enum Decision: Equatable {
        case plant(storeID: String)
        case skip(Skip)
    }

    /// What asked for an evaluation. In the background only a location fix
    /// may, and only during an auto-collect session: that is the one time
    /// Meadow is legitimately awake there, and it keeps no other way alive.
    enum Trigger: Equatable {
        case musicOrTimer
        case locationFix
    }

    /// Whether auto-plant may look at all right now.
    struct Conditions: Equatable {
        var enabled: Bool
        var showsAppleMusic: Bool
        var isPremium: Bool
        var isForeground: Bool
        var isCollecting: Bool

        func allow(_ trigger: Trigger) -> Bool {
            guard enabled, showsAppleMusic, isPremium else { return false }
            return isForeground || (isCollecting && trigger == .locationFix)
        }
    }

    /// Where you are, and what of yours is already planted around you.
    struct Surroundings {
        /// The precise fix only, the same one a manual plant needs.
        var location: CLLocationCoordinate2D?
        /// Your own plantings, newest first.
        var plantings: [Seed]
        var home: HomeZone?
    }

    /// Cheap checks first, and home before anything that compares positions.
    static func decide(_ listening: Listening, in surroundings: Surroundings,
                       lastHandled: Play?, now: Date = .now) -> Decision {
        guard let storeID = listening.storeID else { return .skip(.noStoreID) }
        if isSamePlay(listening, as: lastHandled) { return .skip(.alreadyHandled) }
        guard listening.isPlaying else { return .skip(.notPlaying) }
        guard listening.duration > minimumListen else { return .skip(.tooShort) }
        guard listening.elapsed >= min(minimumListen, listening.duration / 2) else { return .skip(.notYet) }
        guard let location = surroundings.location else { return .skip(.noLocation) }
        guard let home = surroundings.home else { return .skip(.noHome) }
        if home.contains(location) { return .skip(.atHome) }
        if let near = Seed.nearestPlanting(of: storeID, in: surroundings.plantings, from: location, now: now),
           near.distance(from: location) <= GameRules.discoveryRadius {
            return .skip(.plantedNearby)
        }
        return .plant(storeID: storeID)
    }

    static func isSamePlay(_ listening: Listening, as handled: Play?) -> Bool {
        guard let handled, listening.storeID == handled.storeID else { return false }
        return listening.elapsed >= handled.elapsed - replayTolerance
    }

    /// The play to remember after this observation. A plant marks the play
    /// handled even if the write then fails, so one play is one attempt and a
    /// broken network is not retried every few seconds. Another song, or the
    /// same one starting again, forgets it, which is what lets a replay later
    /// plant somewhere else.
    static func remember(_ listening: Listening?, decision: Decision?, previous: Play?) -> Play? {
        guard let listening else { return previous }
        if case .plant(let storeID) = decision { return Play(storeID: storeID, elapsed: listening.elapsed) }
        guard let previous, isSamePlay(listening, as: previous) else { return nil }
        return Play(storeID: previous.storeID, elapsed: max(previous.elapsed, listening.elapsed))
    }
}
