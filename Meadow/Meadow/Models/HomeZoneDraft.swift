import Foundation
import CoreLocation
import MapKit

/// Home while it is being set: where the map's centre pin points and how big
/// the circle is. The editor only draws it; every rule (radius limits, the
/// handle's maths, what a search result becomes, what is saved) lives here so
/// `HomeZoneDraftTests` checks it without a map.
///
/// Home used to be "where I am right now", which fails for anybody setting it
/// up away from home. Now it is any point: searched, dragged or the current fix.
struct HomeZoneDraft: Equatable {
    static let radiusRange: ClosedRange<CLLocationDistance> = 100...1_000
    static let radiusStep: CLLocationDistance = 50

    var latitude: Double
    var longitude: Double
    var radius: CLLocationDistance

    init(latitude: Double, longitude: Double, radius: CLLocationDistance = AutoPlantRule.HomeZone.defaultRadius) {
        self.latitude = latitude
        self.longitude = longitude
        self.radius = Self.snapped(radius)
    }

    /// Editing starts from the saved home, its centre and its radius.
    init(_ home: AutoPlantRule.HomeZone) {
        self.init(latitude: home.latitude, longitude: home.longitude, radius: home.radius)
    }

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    /// What Save writes. Nil for a centre that is not on Earth, so a broken
    /// camera reading can never become a zone nothing is ever inside.
    var homeZone: AutoPlantRule.HomeZone? {
        guard CLLocationCoordinate2DIsValid(coordinate), latitude.isFinite, longitude.isFinite else { return nil }
        return .init(latitude: latitude, longitude: longitude, radius: Self.snapped(radius))
    }

    /// The same circle around another point. The radius is the person's
    /// choice and survives moving home.
    mutating func move(to coordinate: CLLocationCoordinate2D) {
        guard CLLocationCoordinate2DIsValid(coordinate) else { return }
        latitude = coordinate.latitude
        longitude = coordinate.longitude
    }

    /// Whole steps inside the limits. Anything that is not a number keeps the
    /// default rather than becoming a zone of no size.
    static func snapped(_ metres: CLLocationDistance) -> CLLocationDistance {
        guard metres.isFinite else { return AutoPlantRule.HomeZone.defaultRadius }
        let stepped = (metres / radiusStep).rounded() * radiusStep
        return min(max(stepped, radiusRange.lowerBound), radiusRange.upperBound)
    }

    /// One VoiceOver swipe on the circle, or one stepper tap.
    static func stepped(_ metres: CLLocationDistance, by steps: Int) -> CLLocationDistance {
        snapped(metres + Double(steps) * radiusStep)
    }

    // MARK: Handle maths

    /// The map's scale: metres per point, from two coordinates the map put
    /// `points` apart on screen. Measured from the map itself, so it holds at
    /// any zoom and latitude.
    static func metresPerPoint(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D,
                               points: CGFloat) -> CLLocationDistance {
        guard points > 0, CLLocationCoordinate2DIsValid(start), CLLocationCoordinate2DIsValid(end) else { return 0 }
        let metres = CLLocation(latitude: start.latitude, longitude: start.longitude)
            .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
        return metres / Double(points)
    }

    static func points(for metres: CLLocationDistance, metresPerPoint: CLLocationDistance) -> CGFloat {
        guard metresPerPoint > 0 else { return 0 }
        return CGFloat(metres / metresPerPoint)
    }

    /// The radius for the handle at `handle` with the circle's centre at
    /// `centre`, in the map's points: any direction counts, then snapped.
    static func radius(dragging handle: CGPoint, around centre: CGPoint,
                       metresPerPoint: CLLocationDistance) -> CLLocationDistance {
        let distance = hypot(handle.x - centre.x, handle.y - centre.y)
        return snapped(Double(distance) * metresPerPoint)
    }

    /// The camera span that shows the whole circle with a margin.
    static func span(showing radius: CLLocationDistance) -> CLLocationDistance { radius * 3 }

    // MARK: Search

    /// Where a search result points, if it points anywhere usable.
    static func coordinate(of item: MKMapItem) -> CLLocationCoordinate2D? {
        let coordinate = item.location.coordinate
        guard CLLocationCoordinate2DIsValid(coordinate),
              !(coordinate.latitude == 0 && coordinate.longitude == 0) else { return nil }
        return coordinate
    }
}
