import Foundation
import CoreLocation

/// Turns a coordinate into the chain of named areas containing it.
@MainActor
protocol PlaceResolving: AnyObject {
    func places(at coordinate: CLLocationCoordinate2D) async -> [Place]
}

/// Places from Apple's gazetteer.
///
/// The documented fallback, promoted to the first implementation: the real
/// answer is a `places` table of boundary polygons with `ST_Contains` at insert
/// time, and that lives on a server which is not deployed yet. Everything built
/// on top of this — the stamp on write, the feed's indexed lookup on
/// `placeIDs`, the widen control — is already the shape the polygon version
/// slots into, so swapping it is one type.
///
/// Two known compromises while this is the source:
///
/// - Apple gives `subLocality` and `locality` but nothing between them, so the
///   three-level hierarchy collapses to two. Districts appear only where the
///   gazetteer happens to name one.
/// - Room membership is decided by the *name* Apple returns for a point, not by
///   a boundary. Two people either side of a street can land in different rooms
///   if the gazetteer disagrees with itself, which polygons would fix.
@MainActor
final class GeocoderPlaceResolver: PlaceResolving {
    private let geocoder = CLGeocoder()
    private var cache: [String: [Place]] = [:]
    private var inFlight: [String: Task<[Place], Never>] = [:]

    /// Three decimals is about 110 m — finer than any room this resolves to, and
    /// coarse enough that walking down a street is one lookup rather than fifty.
    /// `CLGeocoder` is rate-limited hard enough that this is not optional.
    private func key(_ coordinate: CLLocationCoordinate2D) -> String {
        String(format: "%.3f,%.3f", coordinate.latitude, coordinate.longitude)
    }

    func places(at coordinate: CLLocationCoordinate2D) async -> [Place] {
        let key = key(coordinate)
        if let cached = cache[key] { return cached }
        if let running = inFlight[key] { return await running.value }

        let task = Task { [geocoder] () -> [Place] in
            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            guard let mark = try? await geocoder.reverseGeocodeLocation(location).first else {
                return []
            }
            return Self.chain(from: mark)
        }
        inFlight[key] = task
        let places = await task.value
        inFlight[key] = nil
        // A failed lookup is not cached: no network now does not mean no
        // network in a minute, and an empty chain would stick for the session.
        if !places.isEmpty { cache[key] = places }
        return places
    }

    /// Finest first. The city is always last and always present when anything
    /// is — it is the floor the feed widens to.
    static func chain(from mark: CLPlacemark) -> [Place] {
        guard let city = mark.locality, !city.isEmpty else { return [] }
        let cityID = Place.id(.city, city)
        var chain: [Place] = []

        if let area = mark.subLocality, !area.isEmpty, area != city {
            chain.append(Place(id: Place.id(.neighbourhood, area, within: cityID),
                               name: area, level: .neighbourhood))
        }
        chain.append(Place(id: cityID, name: city, level: .city))
        return chain
    }
}
