import Foundation
import CoreLocation

/// How fast the development walk simulator moves, and how often it reports a
/// fix. The owner tests movement from a walk to a plane, so the speed slider
/// is logarithmic: a linear 1–250 m/s slider would give walking its first
/// pixel and the rest to aircraft.
struct WalkPace: Equatable {
    /// Metres per second.
    var speed: Double
    /// Seconds between simulated fixes.
    var interval: TimeInterval

    static let speedRange: ClosedRange<Double> = 1...250
    static let intervalRange: ClosedRange<TimeInterval> = 0.5...5

    /// A walk reported once a second, about what a phone's GPS does on foot.
    static let standard = WalkPace(speed: Preset.walk.speed, interval: 1)

    /// The fastest the server believes (`meadow_check_position`): a fix more
    /// than 500 m from the last accepted one, faster than this, is refused
    /// with MW430 and not kept as the new anchor, so every later fix is
    /// refused too until the walk slows down.
    static let serverSpeedLimit: Double = 100

    enum Preset: CaseIterable, Identifiable {
        case walk, run, bike, car, highway, train, plane

        var id: Self { self }

        var speed: Double {
            switch self {
            case .walk: 1.4
            case .run: 3
            case .bike: 6
            case .car: 14
            case .highway: 30
            case .train: 40
            case .plane: 250
            }
        }

        var title: String {
            switch self {
            case .walk: "Walk"
            case .run: "Run"
            case .bike: "Bike"
            case .car: "Car"
            case .highway: "Highway"
            case .train: "Train"
            case .plane: "Plane"
            }
        }
    }

    /// Metres moved per fix.
    var stepMeters: Double { speed * interval }

    var kilometresPerHour: Double { speed * 3.6 }

    /// The server would refuse this walk's fixes once it has gone 500 m.
    var isRefusedByServer: Bool { speed > Self.serverSpeedLimit }

    /// The preset this speed is (within 5%), if any.
    var preset: Preset? {
        Preset.allCases.first { abs($0.speed - speed) <= $0.speed * 0.05 }
    }

    /// Slider position 0...1 for a speed, on a log scale over `speedRange`.
    static func position(forSpeed speed: Double) -> Double {
        let low = log(speedRange.lowerBound), high = log(speedRange.upperBound)
        let clamped = min(max(speed, speedRange.lowerBound), speedRange.upperBound)
        return (log(clamped) - low) / (high - low)
    }

    /// The inverse of `position(forSpeed:)`.
    static func speed(atPosition position: Double) -> Double {
        let low = log(speedRange.lowerBound), high = log(speedRange.upperBound)
        let clamped = min(max(position, 0), 1)
        return exp(low + clamped * (high - low))
    }

    /// One fix's move from `current` toward `target`. Arrives exactly when the
    /// target is within a step, so a fast walk does not overshoot and orbit.
    struct Step {
        var coordinate: CLLocationCoordinate2D
        var moved: Double
        var arrived: Bool
    }

    static func advance(from current: CLLocationCoordinate2D, toward target: CLLocationCoordinate2D,
                        meters: Double) -> Step {
        let remaining = CLLocation(latitude: current.latitude, longitude: current.longitude)
            .distance(from: CLLocation(latitude: target.latitude, longitude: target.longitude))
        guard remaining > meters else { return Step(coordinate: target, moved: remaining, arrived: true) }
        let fraction = meters / remaining
        let next = CLLocationCoordinate2D(
            latitude: current.latitude + (target.latitude - current.latitude) * fraction,
            longitude: current.longitude + (target.longitude - current.longitude) * fraction)
        return Step(coordinate: next, moved: meters, arrived: false)
    }

    /// How far the next waypoint is: a few hundred metres on foot, and at
    /// least ten fixes away at speed, so a car does not turn every fix.
    func waypointDistance(random: Double) -> Double {
        max(250 + 200 * random, stepMeters * 10)
    }
}

/// Whether the Explore camera follows the person, as a state machine the
/// view only reads. The bug it replaced: every simulated fix (four a second)
/// animated the camera for 0.4 s, so a camera move was always in flight and a
/// pan kept being dragged back; follow only turned off after 12 pt of drag
/// that those moves kept interrupting.
struct MapFollow: Equatable {
    private(set) var isFollowing = true
    /// A finger is on the map. Fixes never move the camera under it.
    private(set) var isTouching = false

    /// Points of drag that mean "let me look elsewhere".
    static let panThreshold: Double = 12

    /// The recenter flight in progress, by number, so a late timeout from an
    /// older flight cannot end a newer one.
    ///
    /// Why it exists (1.2.4): every fix used to start its own short camera
    /// move while following, and one landing mid-flight cancelled the flight
    /// and began again from wherever the camera had got to. MapKit stretches a
    /// long move, so each restart covered a sliver of the way, and tapping
    /// Locate from across town took 30 to 40 seconds of tiny steps. Fixes now
    /// wait until the flight lands.
    private(set) var flight: Int?
    private var flightCount = 0
    /// A finger touched the map during the flight. MapKit cancels a camera
    /// animation under a pinch, so the next settle ends the flight wherever
    /// it got to.
    private var flightTouched = false

    /// A touch on the map moved `distance` points from where it started.
    /// A tap (no travel) keeps following, so tapping a marker does not.
    mutating func touchMoved(distance: Double) {
        isTouching = true
        if flight != nil { flightTouched = true }
        if distance >= Self.panThreshold {
            isFollowing = false
            flight = nil
        }
    }

    mutating func touchEnded() { isTouching = false }

    /// The locate button: follow again. It never touches the walk simulator.
    mutating func locate() { isFollowing = true }

    /// Follow again, flying there first: fixes hold until `landed` or a
    /// settle that `cameraSettled` accepts. Returns the flight's number.
    @discardableResult
    mutating func beginFlight() -> Int {
        isFollowing = true
        flightCount += 1
        flight = flightCount
        flightTouched = false
        return flightCount
    }

    /// The flight `id` is over (its timeout fired). Ignored for an older flight.
    mutating func landed(_ id: Int) {
        if flight == id { flight = nil }
    }

    /// The camera stopped moving. Ends the flight when it stopped on the
    /// target, or when a finger touched the map on the way (MapKit cancels
    /// the animation then). A settle elsewhere without a touch is the move
    /// the flight itself interrupted, and is ignored. True if a flight ended.
    mutating func cameraSettled(nearTarget: Bool) -> Bool {
        guard flight != nil, nearTarget || flightTouched else { return false }
        flight = nil
        return true
    }

    /// Something moved the camera elsewhere on purpose (the compass framing a seed).
    mutating func stop() {
        isFollowing = false
        flight = nil
    }

    var isFlying: Bool { flight != nil }

    /// Whether a new fix, real or simulated, moves the camera. A fix never
    /// changes `isFollowing`.
    var followsFix: Bool { isFollowing && !isTouching && flight == nil }
}
