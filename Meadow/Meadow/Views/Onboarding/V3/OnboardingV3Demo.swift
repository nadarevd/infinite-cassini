import CoreLocation
import Foundation

/// The guest's demo world for beats 2 to 5: the mystery seeds in the
/// Toronto Music Garden, the simulated walk to one, its reveal and collect, and the song the
/// guest picks for their own seed. Pure, so every rule is tested without a
/// view; nothing here writes to a server.
struct OnboardingV3Demo: Equatable {
    /// Metres from the seed when the walk starts.
    static let walkStart: Double = 500
    /// The collect radius: inside it a mystery turns over (`MysteryFunnel`).
    static let revealRadius: Double = 50
    /// Held down, the walk covers 500 m to 50 m in five seconds.
    static let walkSpeed: Double = 90

    /// Where the demo seeds grow: the Toronto Music Garden on Queens Quay
    /// West. Open, low and by the water, so no tower hides a marker (Yonge
    /// and Bloor's did), and a garden laid out to a Bach suite suits Meadow.
    static let centre = CLLocationCoordinate2D(latitude: 43.6370, longitude: -79.3940)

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

    /// The one-tap walk: puts the walker `remaining` metres from the seed
    /// (the flow eases it there frame by frame). True exactly once: the
    /// step that crosses into the reveal radius.
    @discardableResult
    mutating func walk(toRemaining metres: Double) -> Bool {
        guard targetID != nil, !isRevealed else { return false }
        remaining = max(Self.revealRadius, min(remaining, metres))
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

    /// Back to `step` as the guest left it going forward, undoing what the
    /// later beats did: the fly-in has nothing chosen or walked yet, and the
    /// walk has its seed open but not yet collected. Choices made on or
    /// before `step` (the song, the found seed's song) stay.
    mutating func rewind(to step: OnboardingV3Step) {
        if step <= .flyIn {
            targetID = nil
            remaining = Self.walkStart
            isRevealed = false
        }
        if step <= .walk { isCollected = false }
    }

    /// Every seed the walker stands within the reveal radius of, by real
    /// distance. The walk is laid out so this is only ever the target.
    func seedsInReach() -> [Seed] {
        guard let here = walker().map({ CLLocation(latitude: $0.latitude, longitude: $0.longitude) }) else {
            return []
        }
        return seeds.filter {
            here.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude)) <= Self.revealRadius + 0.5
        }
    }

    /// Gives the first seed the real catalog song, once it is found.
    mutating func useTrack(_ track: MusicTrack) {
        guard !seeds.isEmpty else { return }
        seeds[0].track = track
    }

    /// The bearing of the walk: down from Queens Quay to the shore, across
    /// the line the seeds stand on. It used to run along the shore, through
    /// the other seeds: walking to one left the walker 20 m from its
    /// neighbour, which stayed a mystery inside the 50 m that opens it.
    /// Across the line, the walk ends 86 m from the nearest other seed.
    static let walkBearing: Double = 160

    /// Where the walker stands: on the line from the start (inland,
    /// north-north-west of the seed) to the seed, `remaining` metres out.
    func walker() -> CLLocationCoordinate2D? {
        guard let target else { return nil }
        return Self.alongWalk(target.coordinate, metres: -remaining)
    }

    /// `metres` from `point` along the walk's bearing (negative: back down it).
    static func alongWalk(_ point: CLLocationCoordinate2D, metres: Double) -> CLLocationCoordinate2D {
        offset(point, bearing: walkBearing, metres: metres)
    }

    /// `metres` from `point` toward `bearing` (degrees from north).
    static func offset(_ point: CLLocationCoordinate2D, bearing: Double, metres: Double) -> CLLocationCoordinate2D {
        let angle = bearing * .pi / 180
        return MockFixtures.offset(point, east: metres * sin(angle), north: metres * cos(angle))
    }

    // MARK: - Fixtures

    private struct Place {
        /// Metres east and north of `centre`.
        var east: Double, north: Double
        var skin: String
    }

    private static let layout = [
        // Spread along the garden, which follows the shore east-north-east,
        // 70 m apart: at the fly-in's camera that is a clear gap between
        // markers, so each one can be tapped, and all four stay on screen.
        // The walk comes in across this line (`walkBearing`), never along it.
        Place(east: -33, north: -12, skin: "glossy"),
        Place(east: -99, north: -36, skin: "cherry-blossom"),
        Place(east: 33, north: 12, skin: "liquid-glass"),
        Place(east: 99, north: 36, skin: "vinyl")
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
    /// The rustle patch beyond the demo seeds, at the garden's east end.
    static let rustleCentre = MockFixtures.offset(centre, east: 170, north: 40)
}
