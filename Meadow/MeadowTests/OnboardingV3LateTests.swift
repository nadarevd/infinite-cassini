import XCTest
import CoreLocation
@testable import Meadow

/// Onboarding v3's beats 6 to 9: the held seed, the account, completion.
@MainActor
final class OnboardingV3LateTests: XCTestCase {

    // MARK: - Beats 6 to 9

    private let here = CLLocationCoordinate2D(latitude: 43.6465, longitude: -79.4637)

    func testPlantingHoldsTheSeedOnlyOnceLocatedAndHeldLongEnough() {
        let track = OnboardingV3Demo().seeds[0].track
        var planting = OnboardingV3Planting()
        XCTAssertFalse(planting.hold(seconds: 5, track: track), "no location yet")
        planting.ask()
        planting.locate(here)
        XCTAssertFalse(planting.hold(seconds: 0.5, track: track))
        planting.release()
        XCTAssertEqual(planting.holdProgress, 0, "letting go drains the ring")
        XCTAssertFalse(planting.hold(seconds: 5, track: nil), "no song, nothing to plant")
        XCTAssertTrue(planting.hold(seconds: OnboardingV3Planting.holdDuration, track: track))
        XCTAssertEqual(planting.held?.track, track)
        XCTAssertEqual(planting.held?.latitude ?? 0, here.latitude, accuracy: 1e-9)
        XCTAssertFalse(planting.hold(seconds: 1, track: track), "planted once")
    }

    func testMovingThePinMovesTheHeldSpot() {
        let track = OnboardingV3Demo().seeds[0].track
        var planting = OnboardingV3Planting()
        planting.locate(here)
        let park = CLLocationCoordinate2D(latitude: 43.65, longitude: -79.47)
        planting.movePin(to: park)
        XCTAssertEqual(planting.spot?.latitude, here.latitude, "only while moving")
        planting.startMovingPin()
        XCTAssertFalse(planting.canPlant, "not while the pin is moving")
        planting.movePin(to: park)
        planting.finishMovingPin()
        planting.hold(seconds: 2, track: track)
        XCTAssertEqual(planting.held?.latitude, park.latitude)
    }

    func testDeniedLocationLeavesTheSeedWaiting() {
        let track = OnboardingV3Demo().seeds[0].track
        var planting = OnboardingV3Planting()
        planting.ask()
        planting.deny()
        XCTAssertTrue(planting.isWaiting(track: track))
        planting.locate(here)
        XCTAssertEqual(planting.location, .denied, "a late fix does not undo the refusal")
        XCTAssertFalse(planting.hold(seconds: 5, track: track))
        XCTAssertNil(planting.held)
        XCTAssertTrue(OnboardingV3Planting().isWaiting(track: nil), "no song: waiting too")
    }

    func testHeldSeedSurvivesARelaunch() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "OnboardingV3Tests"))
        defaults.removePersistentDomain(forName: "OnboardingV3Tests")
        let held = OnboardingV3HeldSeed(track: OnboardingV3Demo().seeds[0].track,
                                        latitude: here.latitude, longitude: here.longitude)
        held.save(defaults)
        XCTAssertEqual(OnboardingV3HeldSeed.load(defaults), held)
        XCTAssertTrue(OnboardingV3Planting.restoring(held).isPlanted)
        OnboardingV3HeldSeed.clear(defaults)
        XCTAssertNil(OnboardingV3HeldSeed.load(defaults))
    }

    func testTheHeldSeedIsPlantedAfterTheAccountThenAttribution() async {
        let held = OnboardingV3HeldSeed(track: OnboardingV3Demo().seeds[0].track,
                                        latitude: here.latitude, longitude: here.longitude)
        var calls: [String] = []
        let planted = await OnboardingV3AfterAccount.run(
            held: held,
            plant: { seed in calls.append("plant \(seed.latitude)"); return true },
            attribute: { calls.append("attribute") })
        XCTAssertTrue(planted)
        XCTAssertEqual(calls, ["plant \(here.latitude)", "attribute"])

        calls = []
        let none = await OnboardingV3AfterAccount.run(
            held: nil, plant: { _ in calls.append("plant"); return true }, attribute: { calls.append("attribute") })
        XCTAssertFalse(none)
        XCTAssertEqual(calls, ["attribute"], "nothing held, nothing planted; attribution still sent")
    }

    func testAppleEntryShrinksTheAccountBeat() {
        XCTAssertEqual(OnboardingV3AccountForm(hasAccount: true).fields, [.name, .handle, .age])
        XCTAssertEqual(OnboardingV3AccountForm(hasAccount: false).fields.first, .apple)
        XCTAssertEqual(OnboardingV3AccountForm(hasAccount: false, usesEmail: true).fields.first, .email)
        let apple = OnboardingV3AccountForm(hasAccount: true)
        var answers = OnboardingV3AccountForm.Answers(name: "Mia", handle: "mia_r", handleAllowed: true,
                                                      confirmedAge: true)
        XCTAssertTrue(apple.isComplete(answers))
        answers.confirmedAge = false
        XCTAssertFalse(apple.isComplete(answers), "13+ is required")
        answers.confirmedAge = true
        let email = OnboardingV3AccountForm(hasAccount: false, usesEmail: true)
        answers.emailValid = true
        answers.passwordLength = 8
        XCTAssertFalse(email.isComplete(answers), "terms")
        answers.acceptedTerms = true
        XCTAssertTrue(email.isComplete(answers))
        answers.handleAllowed = false
        XCTAssertFalse(email.isComplete(answers), "taken")
    }

    func testAccountMadeOnTheBeatAndFinishOnlyFromLanding() {
        var machine = OnboardingV3Machine()
        machine.start(.tour)
        XCTAssertFalse(machine.hasAccount)
        machine.accountMade()
        XCTAssertTrue(machine.hasAccount)
        machine.finish()
        XCTAssertFalse(machine.isFinished, "only from the last beat")
        while machine.step != .land { machine.advance() }
        machine.finish()
        XCTAssertTrue(machine.isFinished)
    }

    func testCompletionUsesTheOldFlowsFlag() {
        let model = AppModel()
        model.settings.hasOnboarded = false
        model.finishOnboarding()
        XCTAssertTrue(model.settings.hasOnboarded)
    }

    func testTheGlobeFacesTheSun() {
        let noonUTC = ISO8601DateFormatter().date(from: "2026-06-21T12:00:00Z") ?? .now
        let sun = OnboardingV3Sun.subsolarPoint(at: noonUTC)
        XCTAssertEqual(sun.longitude, 0, accuracy: 0.5)
        XCTAssertEqual(sun.latitude, 23.44, accuracy: 0.6)
        let evening = noonUTC.addingTimeInterval(6 * 3600)
        XCTAssertEqual(OnboardingV3Sun.subsolarPoint(at: evening).longitude, -90, accuracy: 0.5)
        XCTAssertEqual(OnboardingV3Shot.globe(at: evening).pose.longitude, -90, accuracy: 0.5)
    }

    // MARK: - Phase 4 edge cases

    func testAppleMusicCardSitsOutTheLaunchThatFinishedV3() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "OnboardingV3Tests.music"))
        defaults.removePersistentDomain(forName: "OnboardingV3Tests.music")
        XCTAssertTrue(AppleMusicPrompt.load(from: defaults).isShown(featureOn: false), "the old flow is unchanged")
        AppleMusicPrompt.deferToNextLaunch(in: defaults)
        let prompt = AppleMusicPrompt.load(from: defaults)
        XCTAssertFalse(prompt.isShown(featureOn: false))
        XCTAssertTrue(prompt.isShown(featureOn: false, launch: "the next launch"))
    }

    func testCompassIntroIsMarkedForTheAccount() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "OnboardingV3Tests.compass"))
        defaults.removePersistentDomain(forName: "OnboardingV3Tests.compass")
        let user = UUID()
        XCTAssertTrue(SeedCompassIntro.shouldShow(for: user, defaults: defaults))
        SeedCompassIntro.markShown(for: user, defaults: defaults)
        XCTAssertFalse(SeedCompassIntro.shouldShow(for: user, defaults: defaults))
    }

    func testHeldSeedWaitsForAnAccount() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "OnboardingV3Tests.held"))
        defaults.removePersistentDomain(forName: "OnboardingV3Tests.held")
        let model = AppModel()
        let held = OnboardingV3HeldSeed(track: OnboardingV3Demo().seeds[0].track,
                                        latitude: here.latitude, longitude: here.longitude)
        held.save(defaults)
        if model.me == nil {
            let outcome = await model.plantHeldSeed(defaults)
            XCTAssertEqual(outcome, .nothingHeld, "no account: nothing is sent")
            XCTAssertEqual(OnboardingV3HeldSeed.load(defaults), held, "and the seed stays held")
        }
        OnboardingV3HeldSeed.clear(defaults)
        let cleared = await model.plantHeldSeed(defaults)
        XCTAssertEqual(cleared, .nothingHeld)
        XCTAssertNil(model.heldSeed)
    }

    func testReplayShrinksTheAccountBeatWithoutAdvancing() {
        var machine = OnboardingV3Machine()
        machine.replaying()
        XCTAssertEqual(machine.step, .welcome)
        XCTAssertTrue(machine.hasAccount)
    }
}
