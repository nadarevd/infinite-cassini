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
    /// A new song's first reading is not trusted: right after the item
    /// changes the system player can still report the previous song's
    /// position, which would count a song as heard the moment it starts.
    static let settle: TimeInterval = 3
    /// Your own live planting of the same song this close blocks another.
    /// The old discovery radius, kept when the map's grew to 500 m.
    static let duplicateRadius: CLLocationDistance = 150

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

    /// When this play of a song was first seen, and the reading its heard
    /// time is measured from. A song only counts as heard for as long as
    /// Meadow has seen it play, so a stale position from the previous song or
    /// a scrub forward cannot plant it early.
    struct Sighting: Equatable {
        var storeID: String
        var firstSeen: Date
        var anchorElapsed: TimeInterval
    }

    enum Skip: Equatable {
        case noStoreID
        /// No title or artist yet. Never planted as "Unknown song".
        case unknownSong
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
    /// may plant, and only while background location runs for auto-collect
    /// or for background auto-plant itself: those are the times Meadow is
    /// legitimately awake there. A fix is also where the song is planted, so
    /// the planting reads the song at the place it is heard.
    enum Trigger: Equatable {
        case musicOrTimer
        case locationFix
    }

    /// Whether auto-plant may look at all right now.
    struct Conditions: Equatable {
        var enabled: Bool
        var showsAppleMusic: Bool
        /// May this account auto-plant at all (free: 3 a week, counted by
        /// the server inside the weekly 10).
        var isPremium: Bool
        var isForeground: Bool
        /// Location is being delivered with the app closed: an auto-collect
        /// session, or background auto-plant's own (`watchesInBackground`).
        var hasBackgroundLocation: Bool
        /// Meadow+ and its "Background auto-plant" switch.
        var plantsInBackground = true
        /// Background plants since midnight, against `backgroundDailyCap`.
        var backgroundPlantsToday = 0

        func allow(_ trigger: Trigger) -> Bool {
            guard enabled, showsAppleMusic, isPremium else { return false }
            if isForeground { return true }
            return plantsInBackground && backgroundPlantsToday < AutoPlantRule.backgroundDailyCap
                && hasBackgroundLocation && trigger == .locationFix
        }
    }

    /// Whether background auto-plant should hold location with Meadow closed.
    ///
    /// This is what used to be missing: background plants were only ever
    /// evaluated on a fix, and fixes only reached a closed Meadow during an
    /// auto-collect session, so with auto-plant alone iOS suspended the app
    /// the moment it left the screen and nothing was ever read or planted.
    ///
    /// Everything here is the person's own opt-in, and nothing is held that
    /// could not plant: no Home zone, the day's cap reached, or no "Always"
    /// each mean no background location (Guideline 2.5.4).
    struct BackgroundWatch: Equatable {
        /// Auto-plant on, with Apple Music in the player and readable.
        var autoPlant: Bool
        var musicAuthorized: Bool
        /// Meadow+ and its "Background auto-plant" switch.
        var plantsInBackground: Bool
        var authorizedAlways: Bool
        var hasHome: Bool
        var backgroundPlantsToday: Int

        var holdsLocation: Bool {
            autoPlant && musicAuthorized && plantsInBackground && authorizedAlways && hasHome
                && backgroundPlantsToday < AutoPlantRule.backgroundDailyCap
        }
    }

    /// Background auto-plants a day, at most: a person who is not looking
    /// must never leave a trail of hundreds of public seeds.
    static let backgroundDailyCap = 20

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
        guard !listening.title.isEmpty, !listening.artist.isEmpty else { return .skip(.unknownSong) }
        if isSamePlay(listening, as: lastHandled) { return .skip(.alreadyHandled) }
        guard listening.isPlaying else { return .skip(.notPlaying) }
        guard listening.duration > minimumListen else { return .skip(.tooShort) }
        guard listening.elapsed >= min(minimumListen, listening.duration / 2) else { return .skip(.notYet) }
        guard let location = surroundings.location else { return .skip(.noLocation) }
        guard let home = surroundings.home else { return .skip(.noHome) }
        if home.contains(location) { return .skip(.atHome) }
        if let near = Seed.nearestPlanting(of: storeID, in: surroundings.plantings, from: location, now: now),
           near.distance(from: location) <= duplicateRadius {
            return .skip(.plantedNearby)
        }
        return .plant(storeID: storeID)
    }

    /// The sighting after this reading: the same one while the song keeps
    /// playing forward, a new one for another song or the same song again.
    static func sight(_ listening: Listening, previous: Sighting?, now: Date = .now) -> Sighting? {
        guard let storeID = listening.storeID else { return nil }
        if let previous, previous.storeID == storeID,
           listening.elapsed >= previous.anchorElapsed - replayTolerance {
            return previous
        }
        return Sighting(storeID: storeID, firstSeen: now, anchorElapsed: listening.elapsed)
    }

    /// `listening` with its position limited to what was seen: nothing until
    /// the sighting settles, then no more than the first reading plus the
    /// time since. Opening Meadow mid-song still counts the part already heard.
    static func seen(_ listening: Listening, in sighting: Sighting?, now: Date = .now) -> Listening {
        guard let sighting, sighting.storeID == listening.storeID else { return listening }
        var seen = listening
        let watched = now.timeIntervalSince(sighting.firstSeen)
        seen.elapsed = watched < settle ? 0 : min(listening.elapsed, sighting.anchorElapsed + watched)
        return seen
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
