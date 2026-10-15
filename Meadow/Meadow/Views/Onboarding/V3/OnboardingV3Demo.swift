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

    /// The walk follows the waterfront promenade (the Martin Goodman Trail
    /// at the water's edge), never a straight line: a straight line from
    /// inland crossed the rail corridor, the Gardiner and Queens Quay. The
    /// promenade runs along the shore, parallel to the seeds' line
    /// (`shoreBearing`), `promenadeOffset` metres toward the water
    /// (`waterBearing`). The walker comes in from the west along it, and at
    /// the target turns off a few steps toward the garden. Along the
    /// promenade every seed stays more than 50 m away, and the walk ends
    /// 50 m from the target, 86 m from its neighbours.
    static let shoreBearing: Double = 70
    static let waterBearing: Double = 160
    static let promenadeOffset: Double = 60

    /// The walk's waypoints, from the start on the promenade to the point
    /// 50 m from `target`: `walkStart - revealRadius` metres long.
    static func route(to target: CLLocationCoordinate2D) -> [CLLocationCoordinate2D] {
        let turn = offset(target, bearing: waterBearing, metres: promenadeOffset)
        let end = offset(target, bearing: waterBearing, metres: revealRadius)
        let along = walkStart - revealRadius - (promenadeOffset - revealRadius)
        let start = offset(turn, bearing: shoreBearing + 180, metres: along)
        return [start, turn, end]
    }

    /// Where the walker stands: on the route, `remaining - revealRadius`
    /// metres of walking short of its end.
    func walker() -> CLLocationCoordinate2D? {
        guard let target else { return nil }
        return Self.point(on: Self.route(to: target.coordinate), metres: Self.walkStart - remaining)
    }

    /// The compass bearing from the walker to the target, degrees from north.
    var bearingToTarget: Double {
        guard let target, let here = walker() else { return Self.shoreBearing }
        return Self.bearing(from: here, to: target.coordinate)
    }

    /// The point `metres` along `route` (clamped to its ends).
    static func point(on route: [CLLocationCoordinate2D], metres: Double) -> CLLocationCoordinate2D {
        var left = max(0, metres)
        for (from, next) in zip(route, route.dropFirst()) {
            let leg = CLLocation(latitude: from.latitude, longitude: from.longitude)
                .distance(from: CLLocation(latitude: next.latitude, longitude: next.longitude))
            if left <= leg, leg > 0 {
                return offset(from, bearing: bearing(from: from, to: next), metres: left)
            }
            left -= leg
        }
        return route.last ?? CLLocationCoordinate2D()
    }

    static func bearing(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D) -> Double {
        let scale = metresPerDegree(at: start.latitude)
        let north = (end.latitude - start.latitude) * scale.north
        let east = (end.longitude - start.longitude) * scale.east
        return (atan2(east, north) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }

    /// `metres` from `point` toward `bearing` (degrees from north), on the
    /// WGS 84 ellipsoid's local scale, so the distances the walk is laid out
    /// with are the distances `CLLocation` measures.
    static func offset(_ point: CLLocationCoordinate2D, bearing: Double, metres: Double) -> CLLocationCoordinate2D {
        let angle = bearing * .pi / 180
        let scale = metresPerDegree(at: point.latitude)
        return CLLocationCoordinate2D(latitude: point.latitude + metres * cos(angle) / scale.north,
                                      longitude: point.longitude + metres * sin(angle) / scale.east)
    }

    static func metresPerDegree(at latitude: Double) -> (north: Double, east: Double) {
        let phi = latitude * .pi / 180
        return (111_132.954 - 559.822 * cos(2 * phi) + 1.175 * cos(4 * phi),
                111_412.84 * cos(phi) - 93.5 * cos(3 * phi))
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
        // The walk comes along the promenade, 60 m toward the water (`route`).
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
