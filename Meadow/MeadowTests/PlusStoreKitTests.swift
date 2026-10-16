import XCTest
import StoreKit
import StoreKitTest
@testable import Meadow

/// The purchase path against `Meadow.storekit` in a StoreKit test session:
/// products and prices, the yearly free week, the account token, the JWS
/// handed to the server, restore, refund and expiry.
@MainActor
final class PlusStoreKitTests: XCTestCase {

    private var session: SKTestSession!
    private var store: SubscriptionStore!
    private var sent: [String] = []

    override func setUp() async throws {
        // MeadowTests/Meadow.storekit links to the app's file, so the
        // tests and the Run scheme always read the same products.
        session = try SKTestSession(configurationFileNamed: "Meadow")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        store = SubscriptionStore()
        sent = []
        store.onTransaction = { [unowned self] jws in sent.append(jws) }
        await store.load()
        // Some machines cannot reach the simulator's StoreKit test daemon
        // (SKTestSession logs "Error saving configuration file", code 3).
        // Skip rather than report the App Store's absence as our failure.
        if store.products.isEmpty {
            throw XCTSkip("StoreKit test session unavailable here: Meadow.storekit served no products.")
        }
    }

    override func tearDown() async throws {
        session.clearTransactions()
        session = nil
        store = nil
    }

    func testLoadsBothPlansYearlyFirstWithItsFreeWeek() throws {
        XCTAssertEqual(store.products.map(\.id), [SubscriptionPlanID.yearly, SubscriptionPlanID.monthly])
        let yearly = try XCTUnwrap(store.product(for: .yearly))
        let monthly = try XCTUnwrap(store.product(for: .monthly))
        XCTAssertEqual(yearly.price, Decimal(string: "35.99"))
        XCTAssertEqual(monthly.price, Decimal(string: "4.99"))
        XCTAssertEqual(yearly.subscription?.subscriptionGroupID, monthly.subscription?.subscriptionGroupID)
        XCTAssertTrue(store.isTrialEligible)
        XCTAssertEqual(yearly.offerCopy(trialEligible: true).trialDays, 7)
        XCTAssertNil(monthly.offerCopy(trialEligible: true).trialDays, "the trial is on yearly only")
        XCTAssertEqual(yearly.monthlyEquivalent?.contains("3.00"), true)
    }

    func testYearlyStartsTheTrialSendsTheJWSAndCarriesTheAccount() async throws {
        let account = UUID()
        let outcome = try await store.purchase(.yearly, account: account)
        XCTAssertEqual(outcome, .subscribed(startedTrial: true))
        XCTAssertTrue(store.isSubscribed)
        XCTAssertEqual(store.activePlan, .yearly)
        XCTAssertTrue(store.isInIntroOffer)
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent.first?.split(separator: ".").count, 3, "a compact JWS")

        var token: UUID?
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result { token = transaction.appAccountToken }
        }
        XCTAssertEqual(token, account)
    }

    func testMonthlyHasNoTrial() async throws {
        let outcome = try await store.purchase(.monthly, account: UUID())
        XCTAssertEqual(outcome, .subscribed(startedTrial: false))
        XCTAssertFalse(store.isInIntroOffer)
    }

    func testRestoreSendsCurrentTransactionsAgain() async throws {
        _ = try await store.purchase(.monthly, account: UUID())
        sent = []
        try await store.restore()
        XCTAssertEqual(sent.count, 1)
        XCTAssertTrue(store.isSubscribed)
    }

    func testRefundEndsTheLocalHint() async throws {
        _ = try await store.purchase(.monthly, account: UUID())
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: transaction.identifier)
        await store.refreshEntitlement()
        XCTAssertFalse(store.isSubscribed)
    }

    /// `expireSubscription` is a no-op in this test environment, so the month
    /// is let run out (auto-renew off, time sped up) and the store's own
    /// expiry check has to notice. Monthly, not the yearly trial: the session
    /// does not give an introductory offer back between tests.
    func testExpiryEndsTheLocalHint() async throws {
        session.timeRate = .oneSecondIsOneDay
        defer { session.timeRate = .realTime }
        _ = try await store.purchase(.monthly, account: UUID())
        XCTAssertTrue(store.isSubscribed)
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.disableAutoRenewForTransaction(identifier: transaction.identifier)
        await store.refreshEntitlement()
        let deadline = Date().addingTimeInterval(60)
        while store.isSubscribed, Date() < deadline { try? await Task.sleep(for: .milliseconds(200)) }
        XCTAssertFalse(store.isSubscribed)
    }

    func testAskToBuyIsPending() async throws {
        session.askToBuyEnabled = true
        let outcome = try await store.purchase(.monthly, account: UUID())
        XCTAssertEqual(outcome, .pending)
        XCTAssertFalse(store.isSubscribed)
        XCTAssertTrue(sent.isEmpty, "nothing reaches the server until it is approved")
    }

    func testAFailedPurchaseThrows() async {
        session.failTransactionsEnabled = true
        session.failureError = .unknown
        do {
            _ = try await store.purchase(.monthly, account: UUID())
            XCTFail("expected a failure")
        } catch {
            XCTAssertFalse(store.isSubscribed)
        }
    }
}
