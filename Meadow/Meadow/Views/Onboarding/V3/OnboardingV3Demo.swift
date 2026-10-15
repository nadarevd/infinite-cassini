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

    /// The walk is a real walk on land. The seeds stand in a line along the
    /// Music Garden, near its water's-edge trail, parallel to the shore
    /// (`shoreBearing`), 80 m apart. Queens Quay's north sidewalk runs
    /// along the garden about 55 m inland of that line, so a walker on it
    /// passes every seed outside the reveal radius. The walk comes in from
    /// Bathurst along Queens Quay, follows the north sidewalk to opposite the
    /// target, and takes a few steps toward it, ending 50 m from it and
    /// more than 90 m from its neighbours.
    ///
    /// The flow asks MapKit for a walking route along the same legs
    /// (`legs(to:)`) and keeps it only if it is honest (`isHonest`); this
    /// hand-made route, checked against the map, is the fallback.
    static let shoreBearing: Double = 82.6
    /// Square to the shore, inland.
    static let inlandBearing: Double = shoreBearing - 90 + 360
    /// From the seed line to the north sidewalk.
    static let sidewalkOffset: Double = 55

    /// Queens Quay West from south of Bathurst to the corner of the garden
    /// (MapKit's own walking route there), metres east and north of
    /// `centre`. All of it is sidewalk; none of it is water.
    private static let approach: [(east: Double, north: Double)] = [
        (-532.6, -286.0), (-357.5, -159.1), (-336.4, -152.3), (-322.8, -137.0), (-314.5, -124.7),
        (-292.9, -106.0), (-262.6, -72.2), (-242.5, -59.9), (-210.3, -47.1), (-214.2, -25.6),
        (-157.0, 1.1), (-145.0, 14.0)
    ]

    /// Where the walk comes in from, the turn onto the north sidewalk, and
    /// the sidewalk opposite `target`: the waypoints MapKit routes between.
    static func legs(to target: CLLocationCoordinate2D) -> [CLLocationCoordinate2D] {
        let start = approach.first.map { MockFixtures.offset(centre, east: $0.east, north: $0.north) } ?? centre
        let corner = sidewalk(opposite: fixtureSeeds.map(\.coordinate).min { $0.longitude < $1.longitude } ?? target)
        return [start, corner, sidewalk(opposite: target)]
    }

    /// The sidewalk point square inland of `seed`.
    static func sidewalk(opposite seed: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        offset(seed, bearing: inlandBearing, metres: sidewalkOffset)
    }

    /// Where every walk ends: 50 m inland of the target.
    static func end(at target: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        offset(target, bearing: inlandBearing, metres: revealRadius)
    }

    /// The hand-made route to `target`: Queens Quay from Bathurst, the
    /// north sidewalk past every seed west of the target, then the last
    /// steps toward it.
    static func fallbackRoute(to target: CLLocationCoordinate2D) -> [CLLocationCoordinate2D] {
        let road = approach.map { MockFixtures.offset(centre, east: $0.east, north: $0.north) }
        let along = fixtureSeeds.map(\.coordinate)
            .filter { $0.longitude <= target.longitude + 1e-9 }
            .sorted { $0.longitude < $1.longitude }
            .map(sidewalk(opposite:))
        return road + along + [end(at: target)]
    }

    /// True if walking `route` opens nothing on the way and ends in reach of
    /// `target` only: every point before the last few steps more than 50 m
    /// from every seed, the end 50 m from the target and more than 80 m
    /// from the others.
    static func isHonest(_ route: [CLLocationCoordinate2D], target: CLLocationCoordinate2D,
                         seeds: [CLLocationCoordinate2D]) -> Bool {
        guard let last = route.last, route.count > 1 else { return false }
        func metres(_ from: CLLocationCoordinate2D, _ end: CLLocationCoordinate2D) -> Double {
            CLLocation(latitude: from.latitude, longitude: from.longitude)
                .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
        }
        guard abs(metres(last, target) - revealRadius) < 1 else { return false }
        for seed in seeds where seed != target {
            if metres(last, seed) <= 80 { return false }
        }
        let total = length(route)
        // Up to 1 m short of the end, sampled every 2 m.
        for walked in stride(from: 0, to: max(0, total - 1), by: 2) {
            let here = point(on: route, metres: walked)
            for seed in seeds where metres(here, seed) <= revealRadius + 0.5 { return false }
        }
        return true
    }

    static func length(_ route: [CLLocationCoordinate2D]) -> Double {
        zip(route, route.dropFirst()).reduce(0) { sum, leg in
            sum + CLLocation(latitude: leg.0.latitude, longitude: leg.0.longitude)
                .distance(from: CLLocation(latitude: leg.1.latitude, longitude: leg.1.longitude))
        }
    }

    /// MapKit's walking route for `id`, if it was found and is honest.
    private(set) var walkedRoutes: [UUID: [CLLocationCoordinate2D]] = [:]

    /// Keeps a walking route for seed `id` if it is honest. True if kept.
    @discardableResult
    mutating func useRoute(_ route: [CLLocationCoordinate2D], for id: UUID) -> Bool {
        // A walk under way keeps the route it started on.
        guard id != targetID || remaining == Self.walkStart,
              let seed = seeds.first(where: { $0.id == id }),
              Self.isHonest(route, target: seed.coordinate, seeds: seeds.map(\.coordinate)) else { return false }
        walkedRoutes[id] = route
        return true
    }

    /// The route the walk to the target follows: MapKit's, or the fallback.
    var route: [CLLocationCoordinate2D]? {
        guard let target else { return nil }
        return walkedRoutes[target.id] ?? Self.fallbackRoute(to: target.coordinate)
    }

    /// Where the walker stands: `remaining - revealRadius` metres of
    /// walking short of the route's end (the route's start, if shorter).
    func walker() -> CLLocationCoordinate2D? {
        guard let route else { return nil }
        return Self.point(on: route, metres: Self.length(route) - (remaining - Self.revealRadius))
    }

    /// Where the walk starts.
    var walkStartPoint: CLLocationCoordinate2D? {
        guard let route else { return nil }
        return Self.point(on: route, metres: Self.length(route) - (Self.walkStart - Self.revealRadius))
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
        // A line along the garden near its water's-edge trail, parallel to
        // the shore, 80 m apart, so the decorated skins (the cherry
        // blossom's petals) clear their neighbours and each can be tapped.
        // West to east: glossy, liquid glass, vinyl, cherry blossom. The
        // first seed listed (the one that falls through the clouds and the
        // default walk target) is liquid glass, near the middle of the
        // street shot, so it never lands at the screen's edge.
        Place(east: -20, north: -12.6, skin: "liquid-glass"),
        Place(east: 140, north: 8.2, skin: "cherry-blossom"),
        Place(east: -100, north: -23, skin: "glossy"),
        Place(east: 60, north: -2.2, skin: "vinyl")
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

extension OnboardingV3Demo {
    /// The middle of the demo seeds' bounding box, where the street shot looks.
    static let seedsMiddle: CLLocationCoordinate2D = {
        let lats = fixtureSeeds.map(\.latitude), lons = fixtureSeeds.map(\.longitude)
        return CLLocationCoordinate2D(latitude: ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2,
                                      longitude: ((lons.min() ?? 0) + (lons.max() ?? 0)) / 2)
    }()
}
