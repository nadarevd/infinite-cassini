import CoreLocation
import Foundation

/// The guest's demo world for beats 2 to 5: the mystery seeds at Yonge and
/// Bloor, the simulated walk to one, its reveal and collect, and the song the
/// guest picks for their own seed. Pure, so every rule is tested without a
/// view; nothing here writes to a server.
struct OnboardingV3Demo: Equatable {
    /// Metres from the seed when the walk starts.
    static let walkStart: Double = 500
    /// The collect radius: inside it a mystery turns over (`MysteryFunnel`).
    static let revealRadius: Double = 50
    /// Held down, the walk covers 500 m to 50 m in five seconds.
    static let walkSpeed: Double = 90

    /// Where the demo seeds grow: just north of Yonge and Bloor.
    static let centre = CLLocationCoordinate2D(latitude: 43.6716, longitude: -79.3863)

    /// The mysteries, real seeds from the tour fixtures moved to the street.
    private(set) var seeds: [Seed]
    private(set) var targetID: UUID?
    private(set) var remaining: Double = walkStart
    private(set) var isRevealed = false
    private(set) var isCollected = false
    /// The guest's own song, kept until the account exists.
    private(set) var chosenTrack: MusicTrack?

    init(seeds: [Seed] = Self.fixtureSeeds) { self.seeds = seeds }

    var target: Seed? { seeds.first { $0.id == targetID } }

    /// The 0 to 1 share of the walk done.
    var walkProgress: Double { (Self.walkStart - remaining) / (Self.walkStart - Self.revealRadius) }

    /// Picks the seed to walk to. Once walking has begun the choice holds.
    mutating func target(_ id: UUID) {
        guard remaining == Self.walkStart, seeds.contains(where: { $0.id == id }) else { return }
        targetID = id
    }

    /// The seed the call to action walks to when none was tapped.
    mutating func targetNearest() {
        if targetID == nil, let first = seeds.first { target(first.id) }
    }

    /// Advances the held walk. True exactly once: the step that crosses into
    /// the reveal radius.
    @discardableResult
    mutating func walk(seconds: Double) -> Bool {
        guard targetID != nil, !isRevealed, seconds > 0 else { return false }
        remaining = max(Self.revealRadius, remaining - seconds * Self.walkSpeed)
        guard remaining <= Self.revealRadius else { return false }
        isRevealed = true
        return true
    }

    /// Collects the revealed seed. False if there is nothing to collect yet.
    @discardableResult
    mutating func collect() -> Bool {
        guard isRevealed, !isCollected else { return false }
        isCollected = true
        return true
    }

    mutating func choose(_ track: MusicTrack?) { chosenTrack = track }

    /// Gives the first seed the real catalog song, once it is found.
    mutating func useTrack(_ track: MusicTrack) {
        guard !seeds.isEmpty else { return }
        seeds[0].track = track
    }

    /// Where the walker stands: on the line from the start (due south of the
    /// seed, up Yonge) to the seed, `remaining` metres out.
    func walker() -> CLLocationCoordinate2D? {
        guard let target else { return nil }
        return MockFixtures.offset(target.coordinate, east: 0, north: -remaining)
    }

    // MARK: - Fixtures

    private struct Place {
        /// Metres east and north of `centre`.
        var east: Double, north: Double
        var skin: String
    }

    private static let layout = [
        Place(east: 0, north: 0, skin: "glossy"),
        Place(east: -110, north: 70, skin: "cherry-blossom"),
        Place(east: 95, north: 120, skin: "liquid-glass"),
        Place(east: 60, north: -90, skin: "vinyl")
    ]

    static let fixtureSeeds: [Seed] = layout.enumerated().map { index, place in
        var seed = TourFixtures.seeds[index]
        let spot = MockFixtures.offset(centre, east: place.east, north: place.north)
        seed.latitude = spot.latitude
        seed.longitude = spot.longitude
        seed.planterMarkerSkin = MarkerSkin(rawValue: place.skin)
        seed.isCollectedByMe = false
        seed.collectedAt = nil
        return seed
    }

    /// The demo seed's song, looked up in the preview catalog so it plays a
    /// real 30-second preview. Broadly loved and on every storefront.
    static let demoQuery = "Here Comes the Sun The Beatles"
}

extension OnboardingV3Demo {
    /// The rustle patch beyond the demo seeds, north-east up the street.
    static let rustleCentre = MockFixtures.offset(centre, east: 230, north: 320)
}
