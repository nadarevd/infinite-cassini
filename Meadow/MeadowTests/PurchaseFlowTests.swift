import XCTest
import StoreKit
import StoreKitTest
@testable import Meadow

// End-to-end Meadow+ purchase flows against `Meadow.storekit` in a local
// StoreKit test session (no real money). Two halves:
//
// * `PurchaseFlowStoreKitTests` drives the app's real purchase path
//   (`AppModel.purchasePlus` / `PlusPurchase.buy` -> `SubscriptionStore`)
//   with the server's verify endpoint replaced by a recording stub. These
//   need the simulator's StoreKit test daemon and skip when it is absent.
// * `PurchaseFlowCopyTests` pins the paywall copy against the storekit file
//   and the gate rules, with no daemon needed.

/// Stands in for the server's verify endpoint (`syncPlusTransaction`).
@MainActor
final class VerifyEndpointStub {
    var received: [String] = []
    /// When false the "server" is down: the JWS arrives but nothing is applied.
    var succeeds = true
    /// A working server confirms the purchase as a paid membership.
    var membership: (String) -> PlusMembership = { _ in
        PlusMembership(status: .plus, expiresAt: .now.addingTimeInterval(30 * 86_400), foundingNumber: nil,
                       foundingSince: nil, showBadges: true, inTrial: false, willRenew: true, productID: nil)
    }

    func attach(to model: AppModel) {
        model.subscriptions.onTransaction = { [unowned self, weak model] jws in
            received.append(jws)
            guard succeeds, let model else { return }
            model.applyPlus(membership(jws))
        }
    }
}

@MainActor
final class PurchaseFlowStoreKitTests: XCTestCase {

    private var session: SKTestSession!
    private var model: AppModel!
    private var server: VerifyEndpointStub!

    private var store: SubscriptionStore { model.subscriptions }

    /// Free user who has used up every seed this week.
    private let exhausted = PlantingAllowance(used: 10, weeklyLimit: 10, usedToday: 3, dailyLimit: 3,
                                              nextFreeAt: .now.addingTimeInterval(3_600))

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "Meadow")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.askToBuyEnabled = false
        session.failTransactionsEnabled = false
        session.clearTransactions()

        model = AppModel()
        model.settings.devPremiumOverride = false
        model.simulatedPlus = nil
        model.plus = .free          // the server says: free
        server = VerifyEndpointStub()
        server.attach(to: model)
        await store.load()
        if store.products.isEmpty {
            throw XCTSkip("StoreKit test session unavailable here: Meadow.storekit served no products.")
        }
    }

    override func tearDown() async throws {
        session?.clearTransactions()
        session = nil
        model = nil
        server = nil
    }

    // MARK: Helpers

    private func assertFreeGates(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(model.isPremium, "should be free", file: file, line: line)
        XCTAssertNotNil(PlantLimit.check(exhausted, isMember: model.isPremium, enforcing: true),
                        "planting should be refused", file: file, line: line)
    }

    private func assertMemberGates(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(model.isPremium, "should be a member", file: file, line: line)
        XCTAssertNil(PlantLimit.check(exhausted, isMember: model.isPremium, enforcing: true),
                     "planting should be allowed", file: file, line: line)
        XCTAssertTrue(model.requirePremium(.statsHistory("year")), "stats should unlock", file: file, line: line)
        XCTAssertTrue(model.requirePremium(.playlistImport), "export should unlock", file: file, line: line)
        XCTAssertNil(model.paywall, "no paywall once a member", file: file, line: line)
    }

    private func paidMembership(_ plan: SubscriptionStore.Plan, trial: Bool = false) -> PlusMembership {
        PlusMembership(status: .plus, expiresAt: .now.addingTimeInterval(trial ? 7 * 86_400 : 30 * 86_400),
                       foundingNumber: nil, foundingSince: nil, showBadges: true, inTrial: trial,
                       willRenew: true, productID: plan.rawValue)
    }

    /// Wait for `Transaction.updates` to reach the store's listener.
    private func eventually(_ timeout: TimeInterval = 5, _ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline { try? await Task.sleep(for: .milliseconds(100)) }
    }

    /// Like `eventually`, but re-reads StoreKit each time: for state that
    /// changes in the daemon without a transaction update (renewal info).
    private func refreshUntil(_ timeout: TimeInterval, _ condition: () -> Bool) async {
        let deadline = Date().addingTimeInterval(timeout)
        await store.refreshEntitlement()
        while !condition(), Date() < deadline {
            try? await Task.sleep(for: .milliseconds(250))
            await store.refreshEntitlement()
        }
    }

    // MARK: A) Reactive upgrade

    func testA1_GateThenMonthlyPurchaseFlipsMembershipWithoutRelaunch() async throws {
        assertFreeGates()
        model.previewingPaywalls = true
        XCTAssertFalse(model.requirePremium(.dropLimit))
        XCTAssertEqual(model.paywall?.id, PaywallReason.dropLimit.id, "the gate opens the paywall")
        model.paywall = nil

        server.membership = { _ in self.paidMembership(.monthly) }
        let purchase = PlusPurchase()
        let became = await purchase.buy(.monthly, model: model)
        XCTAssertTrue(became)
        XCTAssertNil(purchase.failure)
        XCTAssertTrue(store.isSubscribed, "observable StoreKit hint flips in-process")
        XCTAssertEqual(store.activePlan, .monthly)
        XCTAssertEqual(server.received.count, 1, "JWS sent to verify endpoint once")
        assertMemberGates()
        // finish(): a finished transaction does not come back as unfinished.
        var unfinished = 0
        for await _ in Transaction.unfinished { unfinished += 1 }
        XCTAssertEqual(unfinished, 0, "transaction.finish() was called")
    }

    func testA2_YearlyPurchaseFlipsMembership() async throws {
        assertFreeGates()
        server.membership = { _ in self.paidMembership(.yearly, trial: true) }
        let outcome = try await model.purchasePlus(.yearly)
        XCTAssertEqual(outcome, .subscribed(startedTrial: true))
        XCTAssertEqual(store.activePlan, .yearly)
        XCTAssertEqual(server.received.count, 1)
        assertMemberGates()
        var unfinished = 0
        for await _ in Transaction.unfinished { unfinished += 1 }
        XCTAssertEqual(unfinished, 0)
    }

    func testA3_CelebrationShowsOnce() async throws {
        // The test host has nobody signed in. A fresh account id per run keeps
        // the once-per-account ledger from remembering an earlier run.
        model.adoptAccountForTesting(UUID())
        server.membership = { _ in self.paidMembership(.monthly) }
        _ = try await model.purchasePlus(.monthly)
        XCTAssertEqual(model.plusCelebration, .member)
        model.plusCelebration = nil
        _ = try await model.purchasePlus(.yearly)   // second subscribe: no replay
        XCTAssertNil(model.plusCelebration, "celebration must play only once")
    }

    /// Bought before the profile loaded: no account yet, so the celebration
    /// waits and plays once the account id is known.
    func testA3b_CelebrationWaitsForTheAccount() async throws {
        server.membership = { _ in self.paidMembership(.monthly) }
        _ = try await model.purchasePlus(.monthly)
        XCTAssertNil(model.plusCelebration, "no account yet")
        XCTAssertTrue(model.pendingMemberCelebration)
        model.adoptAccountForTesting(UUID())
        XCTAssertEqual(model.plusCelebration, .member, "plays once the account is known")
        XCTAssertFalse(model.pendingMemberCelebration)
    }

    /// The server never answers: an honest error, no celebration, and the
    /// StoreKit hint still unlocks this device.
    func testA4_ServerVerifyFailsSaysSoAndDoesNotCelebrate() async throws {
        model.adoptAccountForTesting(UUID())
        server.succeeds = false
        let purchase = PlusPurchase()
        let became = await purchase.buy(.monthly, model: model)
        XCTAssertFalse(became)
        XCTAssertEqual(purchase.failure, PlusSyncError.notConfirmed.localizedDescription)
        XCTAssertNil(model.plusCelebration, "never celebrate what the server has not confirmed")
        XCTAssertEqual(model.plus, .free, "server never agreed")
        XCTAssertEqual(server.received.count, 1, "it was still sent")
        assertMemberGates()
    }

    func testA5_AskToBuyIsPendingThenApprovalArrivesThroughUpdates() async throws {
        session.askToBuyEnabled = true
        let outcome = try await model.purchasePlus(.monthly)
        XCTAssertEqual(outcome, .pending)
        assertFreeGates()
        XCTAssertTrue(server.received.isEmpty)

        let pending = try XCTUnwrap(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: pending.identifier)
        await eventually { store.isSubscribed }
        XCTAssertTrue(store.isSubscribed, "approval arrives via Transaction.updates")
        XCTAssertEqual(server.received.count, 1, "approval forwarded to server")
        assertMemberGates()
    }

    /// A real cancel on the payment sheet comes back as `.userCancelled`
    /// (mapped to `.cancelled`, never thrown) and raises no alert. The test
    /// session cannot stage that: its `failureError = .paymentCancelled`
    /// arrives as `StoreKitError.unknown`, a genuine failure that must still
    /// alert. So the staged failure checks the purchase stays free and says
    /// so, and the cancellation errors StoreKit can throw are pinned directly.
    func testA6_UserCancelStaysFreeWithNoError() async throws {
        XCTAssertTrue(PlusPurchase.isCancellation(StoreKitError.userCancelled))
        XCTAssertTrue(PlusPurchase.isCancellation(SKError(.paymentCancelled)))
        XCTAssertFalse(PlusPurchase.isCancellation(StoreKitError.unknown))

        session.failTransactionsEnabled = true
        session.failureError = .paymentCancelled
        let purchase = PlusPurchase()
        let became = await purchase.buy(.monthly, model: model)
        XCTAssertFalse(became)
        XCTAssertTrue(server.received.isEmpty)
        assertFreeGates()
    }

    func testA7_RestorePurchases() async throws {
        _ = try await store.purchase(.monthly, account: nil)
        server.received = []
        server.membership = { _ in self.paidMembership(.monthly) }
        model.plus = .free
        let purchase = PlusPurchase()
        let restored = await purchase.restore(model: model)
        XCTAssertTrue(restored)
        XCTAssertNil(purchase.failure)
        XCTAssertEqual(server.received.count, 1)
        assertMemberGates()
    }

    func testA7b_RestoreWithNothingSaysSo() async throws {
        // restorePlus re-asks the server. Pin its answer to free: in a full run
        // an earlier test can leave the shared host on the demo world, whose
        // account is Founding, and restore would then "find" Meadow+.
        model.simulatedPlus = .free
        let purchase = PlusPurchase()
        let restored = await purchase.restore(model: model)
        XCTAssertFalse(restored)
        XCTAssertEqual(purchase.failure, "No Meadow+ subscription was found on this Apple Account.")
    }

    func testA8_UpgradeMonthlyToYearly() async throws {
        _ = try await model.purchasePlus(.monthly)
        let outcome = try await model.purchasePlus(.yearly)
        XCTAssertNotEqual(outcome, .cancelled)
        assertMemberGates()
        // Both plans share groupNumber 1 (same level): a crossgrade to a
        // longer duration takes effect at the next renewal, so the plan only
        // changes after renewal.
        try session.forceRenewalOfSubscription(productIdentifier: SubscriptionPlanID.monthly)
        await eventually { store.activePlan == .yearly }
        XCTAssertEqual(store.activePlan, .yearly, "yearly after the crossgrade renews")
        assertMemberGates()
    }

    func testA9_RefundRevokesBackToFree() async throws {
        _ = try await model.purchasePlus(.monthly)
        assertMemberGates()
        let t = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: t.identifier)
        await eventually { !store.isSubscribed }
        XCTAssertFalse(store.isSubscribed, "refund reaches the listener without a manual refresh")
        model.plus = .free  // the server's answer after the refund
        assertFreeGates()
    }

    /// `SKTestSession.expireSubscription` leaves the subscription active in
    /// this test environment (status stays subscribed, expiry unchanged), so
    /// the month is let run out instead: auto-renew off, time sped up, and
    /// no manual refresh. The store's expiry check must end it by itself.
    func testA10_ExpiryBackToFree() async throws {
        session.timeRate = .oneSecondIsOneDay
        defer { session.timeRate = .realTime }
        _ = try await model.purchasePlus(.monthly)
        assertMemberGates()
        let t = try XCTUnwrap(session.allTransactions().first)
        try session.disableAutoRenewForTransaction(identifier: t.identifier)
        await store.refreshEntitlement()
        await eventually(60) { !store.isSubscribed }
        XCTAssertFalse(store.isSubscribed, "the lapse ends the local hint with no relaunch")
        model.plus = .free  // the server's answer after the lapse
        assertFreeGates()
    }

    func testA11_RenewalKeepsAccess() async throws {
        _ = try await model.purchasePlus(.monthly)
        let before = server.received.count
        try session.forceRenewalOfSubscription(productIdentifier: SubscriptionPlanID.monthly)
        await eventually { server.received.count > before }
        XCTAssertGreaterThan(server.received.count, before, "renewal forwarded to server")
        assertMemberGates()
    }

    // MARK: B) 1-week trial

    func testB1_YearlyShowsTrialCopyMonthlyDoesNot() throws {
        XCTAssertTrue(store.isTrialEligible)
        let yearly = try XCTUnwrap(store.offer(for: .yearly))
        let monthly = try XCTUnwrap(store.offer(for: .monthly))
        XCTAssertEqual(yearly.copy.trialDays, 7)
        XCTAssertEqual(yearly.copy.trialTag, "1 week free")
        XCTAssertEqual(yearly.copy.button, "Start 1-week free trial")
        XCTAssertEqual(yearly.copy.barLine, "$35.99 a year after a 1-week free trial")
        XCTAssertTrue(yearly.copy.disclosure.hasPrefix("Meadow+ Yearly. $35.99 a year after a 1-week free trial, charged when the trial ends."))
        XCTAssertNil(monthly.copy.trialDays)
        XCTAssertEqual(monthly.copy.button, "Subscribe for $4.99 a month")
        XCTAssertNil(monthly.copy.trialTag)
    }

    func testB2_TrialStartsInTrialMember() async throws {
        server.membership = { _ in self.paidMembership(.yearly, trial: true) }
        let outcome = try await model.purchasePlus(.yearly)
        XCTAssertEqual(outcome, .subscribed(startedTrial: true))
        XCTAssertTrue(store.isInIntroOffer)
        XCTAssertEqual(model.plus?.inTrial, true)
        assertMemberGates()
    }

    func testB3_TrialConvertsToPaidOnRenewal() async throws {
        _ = try await model.purchasePlus(.yearly)
        XCTAssertTrue(store.isInIntroOffer)
        try session.forceRenewalOfSubscription(productIdentifier: SubscriptionPlanID.yearly)
        await eventually { !store.isInIntroOffer }
        XCTAssertFalse(store.isInIntroOffer, "paid year after the free week")
        XCTAssertTrue(store.isSubscribed)
        assertMemberGates()
    }

    func testB4_CancelDuringTrialKeepsAccessUntilEndThenFree() async throws {
        // Time sped up so the free week runs out in seconds (see A10 for why
        // not expireSubscription); set before buying so the trial uses it.
        session.timeRate = .oneSecondIsOneDay
        defer { session.timeRate = .realTime }
        _ = try await model.purchasePlus(.yearly)
        let t = try XCTUnwrap(session.allTransactions().first)
        try session.disableAutoRenewForTransaction(identifier: t.identifier)
        // The test daemon applies the change asynchronously (seconds under
        // load), so re-read renewal info until it lands rather than once.
        await refreshUntil(60) { store.willAutoRenew == false }
        XCTAssertFalse(store.willAutoRenew)
        assertMemberGates()   // still in the free week
        await eventually(120) { !store.isSubscribed }
        model.plus = .free  // the server's answer once the trial ends
        assertFreeGates()
    }

    func testB5_UsedIntroIsNotShownTrialCopyAgain() async throws {
        _ = try await store.purchase(.yearly, account: nil)
        try session.expireSubscription(productIdentifier: SubscriptionPlanID.yearly)
        await store.refreshEntitlement()
        // Same session, no reload: what the paywall would draw right now.
        let sameSession = try XCTUnwrap(store.offer(for: .yearly))
        // After a reload, as on next launch.
        await store.load()
        let afterReload = try XCTUnwrap(store.offer(for: .yearly))
        XCTAssertFalse(store.isTrialEligible)
        XCTAssertNil(afterReload.copy.trialDays, "no trial copy after reload")
        XCTAssertNil(sameSession.copy.trialDays,
                     "BUG: isTrialEligible is only computed in load(); after using the trial the paywall still offers it until relaunch")
    }

    func testB6_TimeRateAdvancesPastTrial() async throws {
        // The free week is 7 s here, but the simulator's StoreKit test daemon
        // records the renewal minutes later (observed 3 to 6 minutes on
        // Xcode 27 / iOS 27, the same at ed84757) and often without posting it
        // on `Transaction.updates`. So no fixed sleep: wait for the app's own
        // re-checks after the lapse to pick the renewal up, with no manual
        // refresh, under a deadline the daemon can meet.
        executionTimeAllowance = 900
        session.timeRate = .oneSecondIsOneDay
        defer { session.timeRate = .realTime }
        _ = try await model.purchasePlus(.yearly)
        XCTAssertTrue(store.isInIntroOffer)
        await eventually(600) { store.isSubscribed && !store.isInIntroOffer }
        XCTAssertTrue(store.isSubscribed, "renewal picked up without a relaunch")
        await store.refreshEntitlement()
        XCTAssertTrue(store.isSubscribed, "converted to paid, access continues")
        XCTAssertFalse(store.isInIntroOffer)
    }
}

/// Paywall copy vs. the storekit file, and gate rules, without the daemon.
@MainActor
final class PurchaseFlowCopyTests: XCTestCase {

    private struct StoreKitFile: Decodable {
        struct Group: Decodable { var subscriptions: [Sub] }
        struct Sub: Decodable {
            struct Intro: Decodable { var paymentMode: String; var subscriptionPeriod: String }
            var productID: String
            var displayPrice: String
            var groupNumber: Int
            var introductoryOffer: Intro?
            var recurringSubscriptionPeriod: String
        }
        var subscriptionGroups: [Group]
    }

    private func config() throws -> [String: StoreKitFile.Sub] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Meadow", withExtension: "storekit"))
        let file = try JSONDecoder().decode(StoreKitFile.self, from: Data(contentsOf: url))
        return Dictionary(uniqueKeysWithValues: file.subscriptionGroups.flatMap(\.subscriptions).map { ($0.productID, $0) })
    }

    func testConfigMatchesTheBrief() throws {
        let c = try config()
        let yearly = try XCTUnwrap(c[SubscriptionPlanID.yearly])
        let monthly = try XCTUnwrap(c[SubscriptionPlanID.monthly])
        XCTAssertEqual(yearly.displayPrice, "35.99")
        XCTAssertEqual(yearly.introductoryOffer?.paymentMode, "free")
        XCTAssertEqual(yearly.introductoryOffer?.subscriptionPeriod, "P1W")
        XCTAssertEqual(monthly.displayPrice, "4.99")
        XCTAssertNil(monthly.introductoryOffer)
    }

    /// The yearly card's badge: $35.99 against 12 x $4.99 ($59.88) saves 40%.
    func testYearlySavesFortyPercent() {
        XCTAssertEqual(PlusPlanOffer.savings(yearly: Decimal(string: "35.99")!, monthly: Decimal(string: "4.99")!), "Save 40%")
        XCTAssertNil(PlusPlanOffer.savings(yearly: 60, monthly: 5), "no saving, no badge")
    }

    /// The copy the paywall renders for the config's trial.
    func testYearlyTrialCopyMatchesConfig() {
        let copy = PlusOfferCopy(price: "$35.99", period: .year, trialDays: 7)
        XCTAssertEqual(copy.trialTag, "1 week free")
        XCTAssertEqual(copy.button, "Start 1-week free trial")
        XCTAssertEqual(copy.barLine, "$35.99 a year after a 1-week free trial")
        XCTAssertEqual(copy.disclosure,
                       "Meadow+ Yearly. $35.99 a year after a 1-week free trial, charged when the trial ends. Renews automatically every year until you cancel. Cancel at least 24 hours before it renews in Settings › Apple Account › Subscriptions.")
    }

    /// 3.1.2: the billed price leads; "free" never opens a price line or button.
    func testBilledPriceLeadsAndCopyRules() {
        let copy = PlusOfferCopy(price: "$35.99", period: .year, trialDays: 7)
        XCTAssertTrue(copy.barLine.hasPrefix("$35.99"))
        for line in [copy.button, copy.barLine, copy.disclosure] {
            XCTAssertFalse(line.lowercased().hasPrefix("free"), line)
            XCTAssertFalse(line.contains("\u{2014}"), "no em dashes: \(line)")
            XCTAssertFalse(line.lowercased().contains("forever"), line)
        }
    }

    func testIneligibleAndMonthlyShowNoFreeWording() {
        for copy in [PlusOfferCopy(price: "$35.99", period: .year, trialDays: nil),
                     PlusOfferCopy(price: "$4.99", period: .month, trialDays: nil)] {
            XCTAssertNil(copy.trialTag)
            for line in [copy.button, copy.disclosure, copy.barLine] {
                XCTAssertFalse(line.localizedCaseInsensitiveContains("free"), line)
            }
        }
    }

    /// PRICING.md wants the trial replaced by a $0.99 first month. If that
    /// lands as a `payAsYouGo` intro, `offerCopy` returns no trial and the
    /// paywall says nothing about $0.99 at all: the copy only knows free trials.
    func testPricingDocIntroWouldRenderNoIntroCopy() {
        // `offerCopy` only reads `.freeTrial`; a paid intro yields trialDays == nil,
        // so copy is identical to "no offer".
        let copy = PlusOfferCopy(price: "$4.99", period: .month, trialDays: nil)
        XCTAssertFalse(copy.disclosure.contains("0.99"), "no intro-price copy path exists")
    }

    /// 2.1: a purchase is only confirmed by a fresh server answer that is a membership.
    func testPurchaseNeedsTheServersConfirmation() {
        let paid = PlusMembership(status: .plus, expiresAt: .now.addingTimeInterval(86_400), foundingNumber: nil,
                                  foundingSince: nil, showBadges: true, inTrial: false, willRenew: true,
                                  productID: nil)
        XCTAssertTrue(PlusPurchaseCheck.serverConfirmed(answersBefore: 0, answersAfter: 1, membership: paid))
        XCTAssertFalse(PlusPurchaseCheck.serverConfirmed(answersBefore: 0, answersAfter: 1, membership: .free),
                       "the server answered free: a refusal")
        XCTAssertFalse(PlusPurchaseCheck.serverConfirmed(answersBefore: 1, answersAfter: 1, membership: paid),
                       "no answer during the purchase: an error, even for an earlier member")
        XCTAssertFalse(PlusPurchaseCheck.serverConfirmed(answersBefore: 0, answersAfter: 0, membership: nil))
        let message = PlusSyncError.notConfirmed.localizedDescription
        XCTAssertTrue(message.contains("Restore Purchases"))
        XCTAssertTrue(message.contains("support@plantasong.com"))
        XCTAssertFalse(message.contains("\u{2014}"))
    }

    func testServerFreeButStoreKitActiveIsMember() {
        XCTAssertTrue(PlusEntitlement.isMember(server: .free, storeKitActive: true))
        XCTAssertFalse(PlusEntitlement.isMember(server: .free, storeKitActive: false))
        let lapsed = PlusMembership(status: .plus, expiresAt: .now.addingTimeInterval(-1), foundingNumber: nil,
                                    foundingSince: nil, showBadges: true, inTrial: false, willRenew: false,
                                    productID: SubscriptionPlanID.monthly)
        XCTAssertFalse(PlusEntitlement.isMember(server: lapsed, storeKitActive: false), "expiry back to free")
    }

    func testOutOfSeedsGateOpensForMembersOnly() {
        let out = PlantingAllowance(used: 10, weeklyLimit: 10, usedToday: 3, dailyLimit: 3, nextFreeAt: nil)
        XCTAssertNotNil(PlantLimit.check(out, isMember: false, enforcing: true))
        XCTAssertNil(PlantLimit.check(out, isMember: true, enforcing: true))
    }

    func testCelebrationLedgerPlaysOncePerAccount() {
        let ledger = PlusCelebrationLedger(defaults: UserDefaults(suiteName: "PurchaseFlow-\(UUID())")!)
        XCTAssertTrue(ledger.shouldPlay(.member, appleID: "a"))
        ledger.markPlayed(.member, appleID: "a")
        XCTAssertFalse(ledger.shouldPlay(.member, appleID: "a"))
        XCTAssertTrue(ledger.shouldPlay(.member, appleID: "b"))
    }
}
