import Foundation

/// The Explore map's camera shape (tilt, compass heading and zoom) as the
/// person last left it. Many people settle on a slight 3D tilt rather than
/// either extreme, and the map used to drop back to flat 2D on every launch.
///
/// The centre is deliberately not saved: the map always opens on where the
/// person is now, and a remembered centre would be stale by the next walk.
struct SavedMapCamera: Codable, Equatable, Sendable {
    var pitch: Double
    var heading: Double
    var distance: Double

    /// MapKit caps pitch well below 90; anything outside these bounds came
    /// from a corrupt value and would open the map somewhere unusable.
    static let pitchRange: ClosedRange<Double> = 0...85
    static let distanceRange: ClosedRange<Double> = 100...50_000

    static let standard = SavedMapCamera(pitch: 0, heading: 0, distance: 900)

    init(pitch: Double, heading: Double, distance: Double) {
        self.pitch = pitch
        self.heading = heading
        self.distance = distance
    }

    /// The same camera with every value inside the range the map can use.
    var clamped: SavedMapCamera {
        func finite(_ value: Double, _ fallback: Double) -> Double { value.isFinite ? value : fallback }
        let heading = finite(heading, 0).truncatingRemainder(dividingBy: 360)
        return SavedMapCamera(
            pitch: min(max(finite(pitch, 0), Self.pitchRange.lowerBound), Self.pitchRange.upperBound),
            heading: heading < 0 ? heading + 360 : heading,
            distance: min(max(finite(distance, Self.standard.distance), Self.distanceRange.lowerBound),
                          Self.distanceRange.upperBound))
    }
}
