import QuartzCore
import SwiftUI

/// The welcome globe's motion: a slow westward turn, the way the Earth turns,
/// that a finger can take over at any moment. Pure, so the feel is tested
/// without a view.
///
/// One rule does everything: the globe has a velocity, and while nobody
/// holds it that velocity relaxes toward the slow turn. A flick therefore
/// coasts and settles back into the turn on its own, from wherever it was
/// let go, with no jump and no pause. (The keyframed spin it replaced could
/// not be touched: a touch cancelled the leg, and the globe stood still
/// until the next leg was due, three or four seconds later.)
struct OnboardingV3Spin: Equatable {
    /// The slow turn, in degrees of longitude a second: the whole Earth, and
    /// every seed on it, comes round in a minute and a half.
    static let turnSpeed = -4.0
    /// How quickly a flick fades into the turn: about two thirds of the way
    /// in this many seconds.
    static let settleTime = 0.9
    /// A flick faster than this would only blur.
    static let maxSpeed = 360.0
    /// The camera never looks past these latitudes: toward a pole MapKit's
    /// globe swung in close, as if zooming on the pole. A drag only ever
    /// turns the globe; its distance changes only on a pinch (`zoom`).
    static let latitudes = -65.0...65.0
    /// How far a pinch may zoom, as camera distances in metres: no closer
    /// than keeps the whole atmosphere inside the welcome's fade.
    static let distances = 24_000_000.0...36_000_000.0

    var pose: OnboardingV3Pose
    /// Degrees a second.
    private(set) var longitudeSpeed = turnSpeed
    private(set) var latitudeSpeed = 0.0
    private(set) var isHeld = false
    /// False with Reduce Motion: the globe only moves when moved.
    var turns = true
    private var zoomStart: Double?

    init(pose: OnboardingV3Pose) { self.pose = pose }

    /// Degrees of turn for a point of drag on a globe `radius` points across,
    /// so the spot under the finger stays under it.
    static func degreesPerPoint(radius: Double) -> Double { (180 / .pi) / max(radius, 1) }

    /// A finger lands: the globe stops under it.
    mutating func grab() {
        isHeld = true
        longitudeSpeed = 0
        latitudeSpeed = 0
    }

    /// The finger moved by `east` and `south` degrees' worth of points:
    /// dragging right turns the globe right, so the camera looks further west.
    mutating func drag(east: Double, south: Double) {
        move(longitude: -east, latitude: south)
    }

    /// The finger lifts with a velocity, in degrees a second.
    mutating func release(east: Double, south: Double) {
        isHeld = false
        longitudeSpeed = Self.clamp(-east, to: -Self.maxSpeed...Self.maxSpeed)
        latitudeSpeed = Self.clamp(south, to: -Self.maxSpeed...Self.maxSpeed)
    }

    /// A pinch: `scale` above 1 brings the Earth closer.
    mutating func zoom(_ scale: Double) {
        let start = zoomStart ?? pose.distance
        zoomStart = start
        pose.distance = Self.clamp(start / max(scale, 0.1), to: Self.distances)
    }

    mutating func endZoom() { zoomStart = nil }

    /// One frame of `seconds`.
    mutating func advance(_ seconds: Double) {
        guard !isHeld, seconds > 0 else { return }
        let fade = exp(-seconds / Self.settleTime)
        let turn = turns ? Self.turnSpeed : 0
        longitudeSpeed = turn + (longitudeSpeed - turn) * fade
        latitudeSpeed *= fade
        move(longitude: longitudeSpeed * seconds, latitude: latitudeSpeed * seconds)
    }

    private mutating func move(longitude: Double, latitude: Double) {
        var next = pose.longitude + longitude
        // MapKit takes -180 to 180; a pose put down whole each frame never
        // interpolates, so wrapping cannot whip the globe the long way round.
        next = (next + 540).truncatingRemainder(dividingBy: 360) - 180
        pose.longitude = next
        let lifted = pose.latitude + latitude
        pose.latitude = Self.clamp(lifted, to: Self.latitudes)
        // Against the pole the coast stops, rather than pressing on.
        if pose.latitude != lifted { latitudeSpeed = 0 }
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(range.upperBound, max(range.lowerBound, value))
    }
}

/// Runs `OnboardingV3Spin` once a display frame while the welcome globe is
/// up, and hands each pose to the map.
@MainActor
final class OnboardingV3GlobeDriver: NSObject {
    var spin: OnboardingV3Spin
    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private var onFrame: ((OnboardingV3Pose) -> Void)?

    init(pose: OnboardingV3Pose) {
        spin = OnboardingV3Spin(pose: pose)
    }

    func start(onFrame: @escaping (OnboardingV3Pose) -> Void) {
        self.onFrame = onFrame
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick))
        // The slow turn reads as smooth at 60; a flick may use the full rate.
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        last = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.targetTimestamp
        // A long gap (the app was away) is not a frame to coast through.
        let seconds = min(now - (last ?? now), 1.0 / 20)
        last = now
        let before = spin.pose
        spin.advance(seconds)
        if spin.pose != before { onFrame?(spin.pose) }
    }
}
