import XCTest
@testable import Meadow

/// Existing accounts never see onboarding or the tour, whichever way in.
final class OnboardingGateTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func profile(joinedAgo: TimeInterval, planted: Int = 0, collected: Int = 0) -> UserProfile {
        var p = UserProfile(id: UUID(), handle: "riya", displayName: "Riya",
                            joinedAt: now.addingTimeInterval(-joinedAgo))
        p.seedsPlanted = planted
        p.seedsCollected = collected
        return p
    }

    private func decide(_ p: UserProfile?, signedIn: Bool = true, onboarded: Bool = false,
                        replay: Bool = false) -> OnboardingGate.Decision {
        OnboardingGate.decide(isSignedIn: signedIn, profile: p, hasOnboarded: onboarded,
                              replayRequested: replay, now: now)
    }

    /// Fresh install / new build: UserDefaults wiped, Keychain session kept.
    func testRestoredSessionOfAnOldAccountGoesToTheApp() {
        XCTAssertEqual(decide(profile(joinedAgo: 90 * 86_400)), .app)
    }

    /// Apple (welcome, log-in page, account beat) or email for a returning account.
    func testReturningSignInGoesToTheApp() {
        XCTAssertEqual(decide(profile(joinedAgo: 11 * 60)), .app)
    }

    func testAYoungAccountWithSeedsIsReturning() {
        XCTAssertEqual(decide(profile(joinedAgo: 60, planted: 1)), .app)
        XCTAssertEqual(decide(profile(joinedAgo: 60, collected: 2)), .app)
    }

    func testAJustMadeAccountStillOwesOnboarding() {
        XCTAssertEqual(decide(profile(joinedAgo: 30)), .onboarding(newAccount: true))
    }

    func testAnUnloadedProfileNeverTrapsTheAccount() {
        XCTAssertEqual(decide(nil), .app)
    }

    func testOnboardedDeviceGoesToTheApp() {
        XCTAssertEqual(decide(profile(joinedAgo: 30), onboarded: true), .app)
    }

    func testSignedOutSeesOnboarding() {
        XCTAssertEqual(decide(nil, signedIn: false), .onboarding(newAccount: false))
    }

    func testReplayIsTheOnlyWayBackForAnOldAccount() {
        XCTAssertEqual(decide(profile(joinedAgo: 90 * 86_400), replay: true), .onboarding(newAccount: false))
    }

    @MainActor func testFinishingClearsALeftoverReplay() {
        let model = AppModel()
        OnboardingV3Flag.replay(model)
        XCTAssertTrue(OnboardingV3Flag.isReplayPending)
        model.finishOnboarding()
        XCTAssertFalse(OnboardingV3Flag.isReplayPending, "a stale replay must not re-trigger")
    }

    /// Demo world (no auth): the device flag still decides.
    @MainActor func testGateLeavesTheDemoWorldAlone() {
        let model = AppModel()
        model.settings.hasOnboarded = false
        if model.auth == nil {
            XCTAssertEqual(model.gateSignedInAccount(), .onboarding(newAccount: false))
            XCTAssertFalse(model.settings.hasOnboarded)
        }
    }
}
