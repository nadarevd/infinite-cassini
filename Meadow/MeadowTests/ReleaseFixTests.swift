import XCTest
import StoreKit
import MediaPlayer
@testable import Meadow

/// The 1.0 pre-submission fixes, without a StoreKit test session.
@MainActor
final class ReleaseFixTests: XCTestCase {

    private func membership(willRenew: Bool) -> PlusMembership {
        PlusMembership(status: .plus, expiresAt: .now.addingTimeInterval(86_400), foundingNumber: nil,
                       foundingSince: nil, showBadges: true, inTrial: false, willRenew: willRenew, productID: nil)
    }

    // MARK: Restore cancelled

    func testCancellingAppleSignInDuringRestoreIsNoError() {
        XCTAssertNil(PlusPurchase.failureMessage(for: StoreKitError.userCancelled))
        XCTAssertNil(PlusPurchase.failureMessage(for: SKError(.paymentCancelled)))
        XCTAssertNotNil(PlusPurchase.failureMessage(for: StoreKitError.unknown))
        XCTAssertNotNil(PlusPurchase.failureMessage(for: URLError(.notConnectedToInternet)))
    }

    // MARK: Renews / Ends

    func testCancelledInManageSubscriptionReadsEndsBeforeTheServerHears() {
        XCTAssertFalse(PlusRenewalRule.willRenew(server: true, storeKitSpeaks: true, storeKitLeads: false,
                                                 storeKitWillRenew: false))
    }

    func testServerWinsWhenStoreKitStillRenewsOrDoesNotSpeak() {
        XCTAssertFalse(PlusRenewalRule.willRenew(server: false, storeKitSpeaks: true, storeKitLeads: false,
                                                 storeKitWillRenew: true))
        XCTAssertTrue(PlusRenewalRule.willRenew(server: true, storeKitSpeaks: false, storeKitLeads: false,
                                                storeKitWillRenew: false),
                      "another account's StoreKit subscription never speaks for this one")
        XCTAssertTrue(PlusRenewalRule.willRenew(server: true, storeKitSpeaks: true, storeKitLeads: false,
                                                storeKitWillRenew: true))
    }

    func testStoreKitLeadsOrNoServerAnswer() {
        XCTAssertFalse(PlusRenewalRule.willRenew(server: true, storeKitSpeaks: true, storeKitLeads: true,
                                                 storeKitWillRenew: false))
        XCTAssertTrue(PlusRenewalRule.willRenew(server: nil, storeKitSpeaks: false, storeKitLeads: false,
                                                storeKitWillRenew: true))
    }

    // MARK: Already subscribed on another Meadow account

    func testSubscribeOnAnAppleAccountThatAlreadySubscribesElsewhere() {
        XCTAssertTrue(PlusPurchaseCheck.alreadySubscribedElsewhere(storeKitActive: true, membership: .free,
                                                                   purchasedThisSession: false))
        XCTAssertTrue(PlusPurchaseCheck.alreadySubscribedElsewhere(storeKitActive: true, membership: nil,
                                                                   purchasedThisSession: false))
    }

    func testAPlainCancelOrThisAccountsOwnSubscriptionSaysNothing() {
        XCTAssertFalse(PlusPurchaseCheck.alreadySubscribedElsewhere(storeKitActive: false, membership: .free,
                                                                    purchasedThisSession: false))
        XCTAssertFalse(PlusPurchaseCheck.alreadySubscribedElsewhere(storeKitActive: true,
                                                                    membership: membership(willRenew: true),
                                                                    purchasedThisSession: false))
        XCTAssertFalse(PlusPurchaseCheck.alreadySubscribedElsewhere(storeKitActive: true, membership: .free,
                                                                    purchasedThisSession: true))
    }

    func testOtherAccountMessageIsTheExistingOne() {
        XCTAssertEqual(PlusSyncError.otherAccount.localizedDescription,
                       "This Apple Account's Meadow+ belongs to another Meadow account. Sign in to that account to use it.")
    }

    // MARK: System music read off the main thread

    func testPositionIgnoresNonTimes() {
        XCTAssertNil(SystemPlayerSnapshot.position(.nan))
        XCTAssertNil(SystemPlayerSnapshot.position(.infinity))
        XCTAssertEqual(SystemPlayerSnapshot.position(-1), 0)
        XCTAssertEqual(SystemPlayerSnapshot.position(42.5), 42.5)
    }

    func testReaderRunsOffTheMainThreadAndDeliversOnMain() async {
        let reader = SystemPlayerReader(player: MPMusicPlayerController.applicationQueuePlayer)
        let wasMain = await reader.read { _ in Thread.isMainThread }
        XCTAssertFalse(wasMain)
        let delivered = expectation(description: "delivered")
        reader.read({ _ in Thread.isMainThread }) { readOnMain in
            XCTAssertFalse(readOnMain)
            XCTAssertTrue(Thread.isMainThread)
            delivered.fulfill()
        }
        await fulfillment(of: [delivered], timeout: 5)
    }
}
