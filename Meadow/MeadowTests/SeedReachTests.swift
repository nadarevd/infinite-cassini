import XCTest
import CoreLocation
@testable import Meadow

// A fixed point and a viewer, so every case below differs in one thing only.
fileprivate let here = CLLocationCoordinate2D(latitude: 51.5074, longitude: -0.1278)
fileprivate let me = UUID()
fileprivate let someoneElse = UUID()
fileprivate let now = Date(timeIntervalSince1970: 1_757_000_000)

/// Tests for the collect rule.
///
/// This is the rule the product rests on — "you must be within 50 m" — and
/// until `SeedReach` existed there was nowhere to point a check at, because
/// every caller decided it for itself.
final class SeedReachTests: XCTestCase {

    // Distance
    func testDistance() {
        check(seed().reach(from: here, viewer: me, now: now) == .collectable,
              "standing on it is collectable")

        check(seed(metresAway: 49).reach(from: here, viewer: me, now: now) == .collectable,
              "inside 50 m is collectable")

        // The boundary itself, from both sides. The fixture's metres-per-degree
        // is an approximation, so these sit just clear of 50 rather than on it.
        check(seed(metresAway: 49.5).reach(from: here, viewer: me, now: now) == .collectable,
              "just inside 50 m is collectable")

        check(seed(metresAway: 50.5).reach(from: here, viewer: me, now: now).isCollectable == false,
              "just outside 50 m is not collectable")

        check(seed(metresAway: 400).reach(from: here, viewer: me, now: now).isCollectable == false,
              "far away is not collectable")

        if case .tooFar(let metres) = seed(metresAway: 400).reach(from: here, viewer: me, now: now) {
            check(metres > 300 && metres < 500, "tooFar reports roughly the real distance")
        } else {
            XCTFail("400 m away should be tooFar")
        }
    }

    // No fix
    func testNoFix() {
        check(seed().reach(from: nil, viewer: me, now: now) == .locationUnknown,
              "no GPS fix is locationUnknown, not tooFar")
    }

    // Expiry — the case the player panel used to get wrong
    func testExpiry() {
        check(seed(expiresIn: -1).reach(from: here, viewer: me, now: now) == .expired,
              "an expired seed underfoot is expired, not collectable")

        check(seed(expiresIn: 1).reach(from: here, viewer: me, now: now) == .collectable,
              "one second before expiry is still collectable")

        check(seed(expiresIn: 0).reach(from: here, viewer: me, now: now) == .collectable,
              "expiry is exclusive: expiresAt == now has not expired yet")
    }

    // Ownership and prior collection
    func testOwnershipAndPriorCollection() {
        check(seed(planter: me).reach(from: here, viewer: me, now: now) == .ownSeed,
              "your own seed is not collectable")

        check(seed(collected: true).reach(from: here, viewer: me, now: now) == .alreadyCollected,
              "an already-collected seed is not collectable")
    }

    // Precedence — reasons walking cannot fix come first
    func testPrecedence() {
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
    }

    // Settled verdicts — the ones no button should offer
    func testSettledVerdicts() {
        check(SeedReach.expired.isSettled, "expired is settled")
        check(SeedReach.ownSeed.isSettled, "your own seed is settled")
        check(SeedReach.alreadyCollected.isSettled, "already collected is settled")
        check(SeedReach.tooFar(400).isSettled == false, "walking fixes too far")
        check(SeedReach.locationUnknown.isSettled == false, "a fix fixes locationUnknown")
        check(SeedReach.collectable.isSettled == false, "collectable is not settled")
    }

    // The distance a caller is allowed to quote
    func testTheDistanceACallerIsAllowedToQuote() {
        check(SeedReach.tooFar(400).distance == 400, "tooFar hands back its measurement")
        check(SeedReach.collectable.distance == nil, "no distance is quoted when none was decisive")
        check(SeedReach.locationUnknown.distance == nil, "an unknown position quotes no distance")
    }

    // Copy travels with the verdict
    func testCopyTravelsWithTheVerdict() {
        check(SeedReach.collectable.actionLabel == "Collect", "collectable label")
        check(SeedReach.tooFar(90).actionLabel == "Too far away", "tooFar label")
        check(SeedReach.expired.actionLabel == "Expired", "expired label")
        check(SeedReach.ownSeed.actionLabel == "Your seed", "ownSeed label")
    }

    // Expiry has one spelling
    func testExpiryHasOneSpelling() {
        check(seed(expiresIn: -1).isExpired(at: now), "isExpired agrees with reach, after")
        check(seed(expiresIn: 1).isExpired(at: now) == false, "isExpired agrees with reach, before")
        check(seed(expiresIn: 0).isExpired(at: now) == false, "isExpired shares the exclusive boundary")
    }

    // Visibility tiers — 150 m mystery, 80 m revealed, 50 m collect
    func testVisibilityTiers() {
        check(GameRules.discoveryRadius == 150, "discovery radius is 150 m")
        check(GameRules.revealRadius == 80, "reveal radius is 80 m")
        check(GameRules.collectRadius == 50, "collect radius is 50 m")
        check(GameRules.collectRadius < GameRules.revealRadius
              && GameRules.revealRadius < GameRules.discoveryRadius,
              "you see a seed before you can collect it, and find it before you see it")
        check(GameRules.refetchDistance < GameRules.discoveryRadius, "refetch sooner than the map runs out")

        check(seed().visibility(from: here, viewer: me) == .revealed, "underfoot is revealed")
        check(seed(metresAway: 79.5).visibility(from: here, viewer: me) == .revealed, "just inside 80 m is revealed")
        check(seed(metresAway: 80.5).visibility(from: here, viewer: me) == .mystery, "just outside 80 m is a mystery")
        check(seed(metresAway: 140).visibility(from: here, viewer: me) == .mystery, "inside discovery is still a mystery")
        check(seed(metresAway: 60).visibility(from: here, viewer: me) == .revealed
              && seed(metresAway: 60).reach(from: here, viewer: me, now: now).isCollectable == false,
              "60 m: revealed but not collectable — the two tiers are separate")
        check(seed().visibility(from: nil, viewer: me) == .mystery, "no fix keeps others' seeds a mystery")
        check(seed(metresAway: 140, planter: me).visibility(from: here, viewer: me) == .revealed,
              "your own seed is always revealed")
        check(seed(planter: me).visibility(from: nil, viewer: me) == .revealed,
              "your own seed is revealed without a fix")
        check(seed(metresAway: 140, collected: true).visibility(from: here, viewer: me) == .revealed,
              "a collected seed is always revealed")
    }

    // Withheld tracks — what a backend sends beyond 80 m
    func testWithheldTracks() {
        let stripped = seed(metresAway: 140).withholdingTrack()
        check(stripped.isTrackWithheld, "a withheld copy knows it is withheld")
        check(stripped.track.title != "Test" && stripped.message == nil, "a withheld copy carries no song or message")
        check(seed().isTrackWithheld == false, "a normal seed is not withheld")
        check(seed().withholdingTrack().visibility(from: here, viewer: me) == .mystery,
              "a withheld copy stays a mystery even underfoot, until it is refetched")
    }
}

// MARK: - Fixtures

/// A seed `metresAway` due north, planted by someone else, unexpired and
/// uncollected — then varied one field at a time by the callers above.
fileprivate func seed(metresAway: CLLocationDistance = 0,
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
