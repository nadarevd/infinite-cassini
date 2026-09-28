import Foundation
import CoreLocation

/// Standalone checks for which planting a Music app song opens: no app bundle,
/// server, or simulator.
///
/// The pill trusts this match to decide between three sizes and two, so a
/// wrong answer either hides a seed you planted or opens someone else's
/// idea of it.
@main
struct PlantingMatchChecks {

    static let here = CLLocationCoordinate2D(latitude: 51.5074, longitude: -0.1278)
    static let now = Date(timeIntervalSince1970: 1_757_000_000)

    static func main() {
        let near = seed(trackID: "42", metresAway: 50)
        let far = seed(trackID: "42", metresAway: 900)
        let other = seed(trackID: "7", metresAway: 0)
        let expiredNearest = seed(trackID: "42", metresAway: 5, expiresIn: -1)

        // MARK: Store id

        check(Seed.nearestPlanting(of: "42", in: [other], from: here, now: now) == nil,
              "a different store id never matches, however close")
        check(Seed.nearestPlanting(of: "42", in: [], from: here, now: now) == nil,
              "no plantings, no match")
        check(Seed.nearestPlanting(of: "4", in: [near], from: here, now: now) == nil,
              "a prefix of the id is not the id")
        check(Seed.nearestPlanting(of: "library-99", in: [near, other], from: here, now: now) == nil,
              "a library-only song matches nothing")

        // MARK: Nearest

        check(Seed.nearestPlanting(of: "42", in: [far, near, other], from: here, now: now)?.id == near.id,
              "the nearest of two plantings wins")
        check(Seed.nearestPlanting(of: "42", in: [near, far], from: here, now: now)?.id == near.id,
              "order in the list does not matter when there is a fix")
        check(Seed.nearestPlanting(of: "42", in: [far], from: here, now: now)?.id == far.id,
              "a far planting still matches when it is the only one")

        // MARK: Expiry

        check(Seed.nearestPlanting(of: "42", in: [expiredNearest, far], from: here, now: now)?.id == far.id,
              "an expired planting is skipped even when nearest")
        check(Seed.nearestPlanting(of: "42", in: [expiredNearest], from: here, now: now) == nil,
              "only expired plantings, no match")

        // MARK: No fix

        check(Seed.nearestPlanting(of: "42", in: [far, near], from: nil, now: now)?.id == far.id,
              "with no fix, the first listed (newest) planting")
        check(Seed.nearestPlanting(of: "42", in: [expiredNearest, near], from: nil, now: now)?.id == near.id,
              "with no fix, expired plantings are still skipped")

        print("PlantingMatchChecks: \(passed) passed")
    }

    // MARK: - Fixtures

    /// A planting of `trackID` `metresAway` due north, live unless told otherwise.
    static func seed(trackID: String, metresAway: CLLocationDistance,
                     expiresIn: TimeInterval = 3600) -> Seed {
        Seed(id: UUID(),
             planterID: UUID(),
             track: MusicTrack(provider: .previewCatalog, providerTrackID: trackID,
                               title: "Test", artistName: "Test"),
             latitude: here.latitude + (metresAway / 111_320),
             longitude: here.longitude,
             createdAt: now.addingTimeInterval(-3600),
             expiresAt: now.addingTimeInterval(expiresIn))
    }

    // MARK: - Harness

    private static var passed = 0

    private static func check(_ condition: @autoclosure () -> Bool, _ name: String) {
        if !condition() { fail(name) }
        passed += 1
    }

    private static func fail(_ name: String) -> Never {
        FileHandle.standardError.write(Data("Failed: \(name)\n".utf8))
        exit(1)
    }
}
