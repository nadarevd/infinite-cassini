import XCTest
@testable import Meadow

/// The activation funnel (041): what the onboarding flows, the plant flow and
/// the update nudge send and decide.
@MainActor
final class FunnelAnalyticsTests: XCTestCase {

    private let classic = OnboardingFunnel(flow: .classic)

    func testGoingForwardFinishesOneStepAndShowsTheNext() {
        let entries = classic.moved(from: "account", to: "profile", forward: true)
        XCTAssertEqual(entries.map(\.event), [.onboardingStepDone, .onboardingStepShown])
        XCTAssertEqual(entries[0].props["step"], .string("account"))
        XCTAssertEqual(entries[1].props["step"], .string("profile"))
        XCTAssertEqual(entries[1].props["flow"], .string("v1"))
    }

    func testGoingBackOnlyShows() {
        let back = classic.moved(from: "profile", to: "account", forward: false)
        XCTAssertEqual(back.map(\.event), [.onboardingStepShown])
    }

    func testTheFirstScreenIsShownWithNothingFinished() {
        XCTAssertEqual(classic.moved(from: nil, to: "hero", forward: true).map(\.event), [.onboardingStepShown])
    }

    func testEnteringTheTourStartsIt() {
        XCTAssertEqual(classic.moved(from: "hero", to: "tour", forward: true).map(\.event),
                       [.onboardingStepDone, .onboardingStepShown, .onboardingTourStarted])
    }

    /// Every event the app sends must be on the server's allow-list (018 and
    /// 041), or the whole batch is refused. This pins the names 041 adds.
    func testTheNewEventNamesMatchMigration041() {
        let added: [Analytics.Event] = [.onboardingStepDone, .onboardingTourStarted, .appleMusicResult,
                                        .plantSucceeded, .seedRevealed, .seedCollected, .inviteShared,
                                        .inviteRedeemed]
        XCTAssertEqual(added.map(\.rawValue), [
            "onboarding_step_completed", "onboarding_tour_started", "apple_music_result",
            "plant_succeeded", "seed_revealed", "seed_collected", "invite_shared", "invite_redeemed"
        ])
    }

    func testFirstPlantNeedsNoSeedInTheProfileOrTheGarden() {
        XCTAssertTrue(PlantFlowVisit.isFirstPlant(profileCount: 0, plantedInGarden: 0))
        XCTAssertTrue(PlantFlowVisit.isFirstPlant(profileCount: nil, plantedInGarden: 0))
        XCTAssertFalse(PlantFlowVisit.isFirstPlant(profileCount: 0, plantedInGarden: 1), "planted this launch")
        XCTAssertFalse(PlantFlowVisit.isFirstPlant(profileCount: 3, plantedInGarden: 0))
    }

    func testEventsCarryTheSignedInAccount() async {
        let sink = RecordingSink()
        let analytics = Analytics(sink: sink)
        analytics.isEnabled = true
        let account = UUID()
        analytics.log(.appOpened)
        analytics.userID = account
        analytics.log(.plantSucceeded, ["surface": .string("map"), "first": .bool(true)])
        await analytics.flush()
        // The spill file may hold the host app's own events; only ours count.
        let sent = await sink.records.filter { $0.sessionID == analytics.sessionID }
        XCTAssertEqual(sent.map(\.name), ["app_opened", "plant_succeeded"])
        XCTAssertEqual(sent.map(\.userID), [nil, account])
        XCTAssertEqual(sent.last?.props["first"]?.json as? Bool, true)
    }

    // MARK: - Update nudge

    func testOlderBuildsAreNudged() {
        XCTAssertTrue(UpdateNudge.isOlder("0.2.0", than: "0.3.1"))
        XCTAssertTrue(UpdateNudge.isOlder("0.3", than: "0.3.1"))
        XCTAssertFalse(UpdateNudge.isOlder("0.3.1", than: "0.3.1"))
        XCTAssertFalse(UpdateNudge.isOlder("0.10.0", than: "0.9.9"), "numbers, not text")
        XCTAssertFalse(UpdateNudge.isOlder("0.3.1", than: "beta"), "nonsense is never newer")
    }

    func testTheNudgeShowsAtMostOnceADay() {
        let now = Date(timeIntervalSince1970: 2_000_000)
        XCTAssertTrue(UpdateNudge.shouldShow(current: "0.3.0", latest: "0.3.1", lastShown: nil, now: now, paidLaunch: false))
        XCTAssertFalse(UpdateNudge.shouldShow(current: "0.3.0", latest: "0.3.1",
                                              lastShown: now.addingTimeInterval(-3600), now: now, paidLaunch: false))
        XCTAssertTrue(UpdateNudge.shouldShow(current: "0.3.0", latest: "0.3.1",
                                             lastShown: now.addingTimeInterval(-UpdateNudge.interval), now: now, paidLaunch: false))
        XCTAssertFalse(UpdateNudge.shouldShow(current: "0.3.1", latest: nil, lastShown: nil, now: now, paidLaunch: false))
    }

    /// 2.3.1: before paid launch the server limits nobody, so the free notes
    /// say when the limits start; once it reports limits, the plain notes.
    func testFreeLimitNotesFollowTheServer() {
        let unlimited = PlantingAllowance(used: 4, weeklyLimit: nil)
        let limited = PlantingAllowance(used: 4, weeklyLimit: 10, usedToday: 1, dailyLimit: 3)
        XCTAssertTrue(PlantingAllowance.freeLimitsPending(server: unlimited, isMember: false))
        XCTAssertFalse(PlantingAllowance.freeLimitsPending(server: limited, isMember: false))
        XCTAssertFalse(PlantingAllowance.freeLimitsPending(server: unlimited, isMember: true))
        XCTAssertFalse(PlantingAllowance.freeLimitsPending(server: nil, isMember: false), "unknown: plain notes")
        XCTAssertEqual(PlantingAllowance.freeNote("3 a day", pending: true), "Free from 4 November: 3 a day")
        XCTAssertEqual(PlantingAllowance.freeNote("3 a day", pending: false), "Free: 3 a day")
        for line in [PlantingAllowance.pendingFooter, PlantingAllowance.freeNote("5 days", pending: true)] {
            XCTAssertFalse(line.contains("\u{2014}"))
            XCTAssertFalse(line.lowercased().contains("forever"))
        }
    }

    func testTheNudgeNeverShowsInAPaidLaunchBuild() {
        let now = Date(timeIntervalSince1970: 2_000_000)
        XCTAssertFalse(UpdateNudge.shouldShow(current: "0.3.0", latest: "9.9.9", lastShown: nil, now: now,
                                              paidLaunch: true),
                       "App Review installs are sandbox too; a paid build never points at TestFlight")
    }

    func testOutOfSeedsCopyNamesNoDayAndNoNumber() {
        let message = PlantingAllowance.outOfSeedsMessage
        XCTAssertFalse(message.contains("Monday"))
        XCTAssertFalse(message.contains("week"))
        XCTAssertNil(message.rangeOfCharacter(from: .decimalDigits))
    }
}

private actor RecordingSink: AnalyticsSink {
    private(set) var records: [Analytics.Record] = []
    func send(_ records: [Analytics.Record]) async throws { self.records += records }
}
