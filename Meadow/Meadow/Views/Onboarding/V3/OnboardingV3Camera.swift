import CoreLocation
import MapKit
import SwiftUI

/// A camera pose as plain numbers, so flights are planned and tested without
/// MapKit.
struct OnboardingV3Pose: Equatable {
    var latitude: Double
    var longitude: Double
    var distance: Double
    var pitch: Double
    var heading: Double

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    var camera: MapCamera {
        MapCamera(centerCoordinate: coordinate, distance: distance, heading: heading, pitch: pitch)
    }

    init(latitude: Double, longitude: Double, distance: Double, pitch: Double, heading: Double) {
        self.latitude = latitude; self.longitude = longitude
        self.distance = distance; self.pitch = pitch; self.heading = heading
    }

    init(_ camera: MapCamera) {
        self.init(latitude: camera.centerCoordinate.latitude, longitude: camera.centerCoordinate.longitude,
                  distance: camera.distance, pitch: camera.pitch, heading: camera.heading)
    }

    /// Metres between two centres.
    func metres(to other: Self) -> Double {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}

/// The places the onboarding camera can be.
struct OnboardingV3Shot: Equatable {
    enum Kind: Equatable { case globe, city, street, user }

    var kind: Kind
    var pose: OnboardingV3Pose

    /// The whole Earth, facing the sun: centred on the longitude where it is
    /// noon, so the globe is in daylight at any hour (MapKit lights it by
    /// the real time). Tilted north, where most of the seeds are.
    static var globe: Self { globe(at: .now) }

    static func globe(at date: Date) -> Self {
        let sun = OnboardingV3Sun.subsolarPoint(at: date)
        return Self(kind: .globe, pose: .init(latitude: 25, longitude: sun.longitude,
                                              distance: 26_000_000, pitch: 0, heading: 0))
    }

    /// Toronto from the lake, the downtown towers in the frame.
    static let city = Self(kind: .city, pose: .init(latitude: 43.640, longitude: -79.385,
                                                   distance: 9_000, pitch: 50, heading: 340))
    /// Yonge and Bloor at street height, looking down Yonge.
    static let street = Self(kind: .street, pose: .init(latitude: 43.6709, longitude: -79.3857,
                                                       distance: 650, pitch: 62, heading: 160))

    static func user(_ coordinate: CLLocationCoordinate2D) -> Self {
        Self(kind: .user, pose: .init(latitude: coordinate.latitude, longitude: coordinate.longitude,
                                      distance: 600, pitch: 58, heading: 20))
    }
}

/// One move of the camera: either a flight through eased samples, or (with
/// Reduce Motion) a cut hidden behind a cross-fade.
struct OnboardingV3Flight: Equatable {
    enum Style: Equatable {
        case fly, crossfade
        /// The welcome's slow turn of the globe: linear, and long enough
        /// that it never visibly ends.
        case drift
    }

    var style: Style
    var duration: Double
    /// Poses the flight passes through between start and end.
    var waypoints: [OnboardingV3Pose]
    var end: OnboardingV3Pose

    static let crossfadeDuration = 0.5

    /// The welcome globe turns westward 20 degrees in ten minutes, with the
    /// sun, so it never turns into the night.
    static func drift(from start: OnboardingV3Pose) -> Self {
        var end = start
        end.longitude -= 20
        return Self(style: .drift, duration: 600, waypoints: [], end: end)
    }

    /// Plans the move from wherever the camera is now.
    ///
    /// A flight that leaves or reaches the globe passes over the city, so the
    /// dive reads globe, Toronto, street; a flight between two far-apart
    /// streets climbs halfway, so the land below is seen to pass. Short hops
    /// fly straight.
    static func plan(from start: OnboardingV3Pose, to target: OnboardingV3Shot,
                     reduceMotion: Bool) -> Self {
        guard !reduceMotion else {
            return Self(style: .crossfade, duration: crossfadeDuration, waypoints: [], end: target.pose)
        }
        let span = start.metres(to: target.pose)
        let fromGlobe = start.distance > 1_000_000
        let toGlobe = target.kind == .globe
        if (fromGlobe && target.kind == .street) || (toGlobe && start.distance < 2_000) {
            return Self(style: .fly, duration: 3.0, waypoints: [OnboardingV3Shot.city.pose], end: target.pose)
        }
        if fromGlobe || toGlobe {
            return Self(style: .fly, duration: 2.4, waypoints: [], end: target.pose)
        }
        if span > 20_000 {
            let apex = OnboardingV3Pose(latitude: (start.latitude + target.pose.latitude) / 2,
                                        longitude: (start.longitude + target.pose.longitude) / 2,
                                        distance: min(span * 2.2, 8_000_000), pitch: 20,
                                        heading: target.pose.heading)
            return Self(style: .fly, duration: 2.8, waypoints: [apex], end: target.pose)
        }
        return Self(style: .fly, duration: span > 2_000 ? 2.0 : 1.4, waypoints: [], end: target.pose)
    }

    /// The flight as evenly timed poses, eased in and out, with distance
    /// interpolated in log space so a zoom of four orders of magnitude feels
    /// even rather than all happening in the last frame.
    func samples(from start: OnboardingV3Pose, count: Int = 30) -> [OnboardingV3Pose] {
        let legs = [start] + waypoints + [end]
        return (1...count).map { index in
            let eased = style == .drift ? Double(index) / Double(count) : Self.ease(Double(index) / Double(count))
            let scaled = eased * Double(legs.count - 1)
            let leg = min(Int(scaled), legs.count - 2)
            return Self.mix(legs[leg], legs[leg + 1], scaled - Double(leg))
        }
    }

    /// Cubic ease in and out.
    static func ease(_ time: Double) -> Double {
        time < 0.5 ? 4 * time * time * time : 1 - pow(-2 * time + 2, 3) / 2
    }

    static func mix(_ from: OnboardingV3Pose, _ end: OnboardingV3Pose, _ amount: Double) -> OnboardingV3Pose {
        func lerp(_ start: Double, _ end: Double) -> Double { start + (end - start) * amount }
        // The short way round, so a heading of 350 to 10 turns 20 degrees.
        let turn = (end.heading - from.heading + 540).truncatingRemainder(dividingBy: 360) - 180
        return OnboardingV3Pose(latitude: lerp(from.latitude, end.latitude),
                                longitude: lerp(from.longitude, end.longitude),
                                distance: exp(lerp(log(max(from.distance, 1)), log(max(end.distance, 1)))),
                                pitch: lerp(from.pitch, end.pitch),
                                // Unwrapped: keyframes between 359 and 1 would spin the long way.
                                heading: from.heading + turn * amount)
    }
}

/// Drives the one map camera of onboarding v3.
///
/// The map plays `flight` through `mapCameraKeyframeAnimator`, keyed on
/// `flightID`. A new move during a flight starts from the camera where it is,
/// so every flight can be interrupted.
@MainActor
@Observable
final class OnboardingV3CameraDirector {
    private(set) var shot: OnboardingV3Shot
    private(set) var flight: OnboardingV3Flight?
    private(set) var flightID = 0
    /// The pose the map rests at between flights.
    var position: MapCameraPosition
    /// True while a Reduce Motion cut is hidden behind the veil.
    private(set) var isVeiled = false
    /// Where "your location" is. Until the location beat has an answer, the
    /// street stands in for it.
    var userCoordinate: CLLocationCoordinate2D?

    init() {
        let globe = OnboardingV3Shot.globe
        shot = globe
        position = .camera(globe.pose.camera)
    }

    func target(for kind: OnboardingV3Shot.Kind) -> OnboardingV3Shot {
        switch kind {
        case .globe: .globe
        case .city: .city
        case .street: .street
        case .user: userCoordinate.map(OnboardingV3Shot.user) ?? .street
        }
    }

    /// Moves to `kind`. Asking for the shot already held does nothing.
    func go(to kind: OnboardingV3Shot.Kind, reduceMotion: Bool) {
        let next = target(for: kind)
        guard next != shot || flight?.style == .drift else { return }
        let plan = OnboardingV3Flight.plan(from: shot.pose, to: next, reduceMotion: reduceMotion)
        shot = next
        flight = plan
        flightID += 1
        switch plan.style {
        case .fly, .drift: break
        case .crossfade:
            let id = flightID
            isVeiled = true
            Task {
                try? await Task.sleep(for: .seconds(plan.duration / 2))
                guard id == self.flightID else { return }
                self.position = .camera(next.pose.camera)
                self.isVeiled = false
            }
        }
    }

    /// True once the city and street tiles have been fetched (or the wait
    /// for them gave up).
    private(set) var isWarm = false

    /// Fetches the tiles of the first dive's city and street while the
    /// welcome is up, through snapshots the same size and style as the map,
    /// so the dive lands on a drawn city and not on MapKit's loading grid.
    func warmUp(size: CGSize) async {
        guard !isWarm else { return }
        await Self.warm([OnboardingV3Shot.city.pose, OnboardingV3Shot.street.pose], size: size)
        isWarm = true
    }

    /// Fetches the tiles around `poses` (your street, before flying there).
    static func warm(_ poses: [OnboardingV3Pose], size: CGSize) async {
        await withTaskGroup(of: Void.self) { group in
            for pose in poses {
                group.addTask { await Self.snapshot(pose, size: size) }
            }
        }
    }

    /// Waits for `warmUp`, at most `timeout`: a slow network delays the dive
    /// a moment, never blocks it.
    func waitUntilWarm(timeout: Duration) async {
        let deadline = ContinuousClock.now + timeout
        while !isWarm, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    private nonisolated static func snapshot(_ pose: OnboardingV3Pose, size: CGSize) async {
        let options = MKMapSnapshotter.Options()
        options.camera = MKMapCamera(lookingAtCenter: pose.coordinate, fromDistance: pose.distance,
                                     pitch: pose.pitch, heading: pose.heading)
        options.size = size
        let configuration = MKStandardMapConfiguration(elevationStyle: .realistic)
        configuration.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = configuration
        _ = try? await MKMapSnapshotter(options: options).start()
    }

    /// Starts the welcome globe's slow turn. A later move starts from
    /// wherever the turn has got to.
    func drift() {
        guard shot.kind == .globe else { return }
        flight = .drift(from: shot.pose)
        flightID += 1
    }

    /// Puts the camera at `pose` at once, for moves driven frame by frame
    /// (the held walk), without a flight.
    func follow(_ pose: OnboardingV3Pose, kind: OnboardingV3Shot.Kind) {
        shot = OnboardingV3Shot(kind: kind, pose: pose)
        flight = nil
        position = .camera(pose.camera)
    }

    /// Called when a flight's last keyframe lands, so the resting position
    /// matches where the animator left the camera.
    func land(_ id: Int) {
        guard id == flightID, flight?.style == .fly else { return }
        position = .camera(shot.pose.camera)
    }
}
