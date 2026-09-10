import Foundation
import CoreLocation

/// Standalone checks for the collect rule: no app bundle, server, or simulator.
///
/// This is the rule the product rests on — "you must be within 25 m" — and
/// until `SeedReach` existed there was nowhere to point a check at, because
/// every caller decided it for itself.
@main
struct SeedReachChecks {

    // A fixed point and a viewer, so every case below differs in one thing only.
    static let here = CLLocationCoordinate2D(latitude: 51.5074, longitude: -0.1278)
    static let me = UUID()
    static let someoneElse = UUID()
    static let now = Date(timeIntervalSince1970: 1_757_000_000)

    static func main() {
        // MARK: Distance

        check(seed().reach(from: here, viewer: me, now: now) == .collectable,
              "standing on it is collectable")

        check(seed(metresAway: 24).reach(from: here, viewer: me, now: now) == .collectable,
              "inside 25 m is collectable")

        // The boundary itself, from both sides. The fixture's metres-per-degree
        // is an approximation, so these sit just clear of 25 rather than on it.
        check(seed(metresAway: 24.5).reach(from: here, viewer: me, now: now) == .collectable,
              "just inside 25 m is collectable")

        check(seed(metresAway: 25.5).reach(from: here, viewer: me, now: now).isCollectable == false,
              "just outside 25 m is not collectable")

        check(seed(metresAway: 400).reach(from: here, viewer: me, now: now).isCollectable == false,
              "far away is not collectable")

        if case .tooFar(let metres) = seed(metresAway: 400).reach(from: here, viewer: me, now: now) {
            check(metres > 300 && metres < 500, "tooFar reports roughly the real distance")
        } else {
            fail("400 m away should be tooFar")
        }

        // MARK: No fix

        check(seed().reach(from: nil, viewer: me, now: now) == .locationUnknown,
              "no GPS fix is locationUnknown, not tooFar")

        // MARK: Expiry — the case the player panel used to get wrong

        check(seed(expiresIn: -1).reach(from: here, viewer: me, now: now) == .expired,
              "an expired seed underfoot is expired, not collectable")

        check(seed(expiresIn: 1).reach(from: here, viewer: me, now: now) == .collectable,
              "one second before expiry is still collectable")

        check(seed(expiresIn: 0).reach(from: here, viewer: me, now: now) == .collectable,
              "expiry is exclusive: expiresAt == now has not expired yet")

        // MARK: Ownership and prior collection

        check(seed(planter: me).reach(from: here, viewer: me, now: now) == .ownSeed,
              "your own seed is not collectable")

        check(seed(collected: true).reach(from: here, viewer: me, now: now) == .alreadyCollected,
              "an already-collected seed is not collectable")

        // MARK: Precedence — reasons walking cannot fix come first

        check(seed(metresAway: 400, collected: true).reach(from: here, viewer: me, now: now) == .alreadyCollected,
              "already collected beats too far")

        check(seed(metresAway: 400, planter: me).reach(from: here, viewer: me, now: now) == .ownSeed,
              "your own seed beats too far")

        check(seed(metresAway: 400, expiresIn: -1).reach(from: here, viewer: me, now: now) == .expired,
              "expired beats too far")

        check(seed(expiresIn: -1, planter: me).reach(from: here, viewer: me, now: now) == .ownSeed,
              "your own seed beats expired")

        check(seed(expiresIn: -1, collected: true).reach(from: here, viewer: me, now: now) == .alreadyCollected,
              "already collected beats expired")

        check(seed(expiresIn: -1).reach(from: nil, viewer: me, now: now) == .expired,
              "expired beats an unknown position: walking cannot fix either, and one is the real reason")

        // MARK: Settled verdicts — the ones no button should offer

        check(SeedReach.expired.isSettled, "expired is settled")
        check(SeedReach.ownSeed.isSettled, "your own seed is settled")
        check(SeedReach.alreadyCollected.isSettled, "already collected is settled")
        check(SeedReach.tooFar(400).isSettled == false, "walking fixes too far")
        check(SeedReach.locationUnknown.isSettled == false, "a fix fixes locationUnknown")
        check(SeedReach.collectable.isSettled == false, "collectable is not settled")

        // MARK: The distance a caller is allowed to quote

        check(SeedReach.tooFar(400).distance == 400, "tooFar hands back its measurement")
        check(SeedReach.collectable.distance == nil, "no distance is quoted when none was decisive")
        check(SeedReach.locationUnknown.distance == nil, "an unknown position quotes no distance")

        // MARK: Copy travels with the verdict

        check(SeedReach.collectable.actionLabel == "Collect", "collectable label")
        check(SeedReach.tooFar(90).actionLabel == "Too far away", "tooFar label")
        check(SeedReach.expired.actionLabel == "Expired", "expired label")
        check(SeedReach.ownSeed.actionLabel == "Your seed", "ownSeed label")

        // MARK: Expiry has one spelling

        check(seed(expiresIn: -1).isExpired(at: now), "isExpired agrees with reach, after")
        check(seed(expiresIn: 1).isExpired(at: now) == false, "isExpired agrees with reach, before")
        check(seed(expiresIn: 0).isExpired(at: now) == false, "isExpired shares the exclusive boundary")

        print("Passed \(passed) seed reach checks.")
    }

    // MARK: - Fixtures

    /// A seed `metresAway` due north, planted by someone else, unexpired and
    /// uncollected — then varied one field at a time by the callers above.
    static func seed(metresAway: CLLocationDistance = 0,
                     expiresIn: TimeInterval = 3600,
                     planter: UUID = someoneElse,
                     collected: Bool = false) -> Seed {
        // 1 degree of latitude is ~111_320 m; north only, so longitude is untouched.
        let latitude = here.latitude + (metresAway / 111_320)
        return Seed(
            id: UUID(),
            planterID: planter,
            track: MusicTrack(provider: .previewCatalog,
                              providerTrackID: "1",
                              title: "Test",
                              artistName: "Test"),
            latitude: latitude,
            longitude: here.longitude,
            createdAt: now.addingTimeInterval(-3600),
            expiresAt: now.addingTimeInterval(expiresIn),
            isCollectedByMe: collected)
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
