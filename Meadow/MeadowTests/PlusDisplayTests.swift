import XCTest
@testable import Meadow

/// The Settings row and the Meadow+ screen read one rule (`PlusDisplay`), so
/// an account refused for another account's subscription reads Free
/// everywhere, whenever StoreKit's entitlement loads.
final class PlusDisplayTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let yearly = SubscriptionPlanID.yearly

    private func display(_ server: PlusMembership?, active: Bool, refused: Bool) -> PlusDisplay {
        PlusDisplay(server: server, storeKitActive: active, storeKitPlan: active ? yearly : nil,
                    storeKitRefused: refused, now: now)
    }

    /// The bug: the row ignored the refusal, so it said Yearly once StoreKit
    /// had loaded while the screen said free.
    func testRefusedAccountReadsFreeWhateverStoreKitHolds() {
        for server in [PlusMembership.free, nil] as [PlusMembership?] {
            for active in [false, true] {
                let d = display(server, active: active, refused: true)
                XCTAssertEqual(d.shape, .free)
                XCTAssertEqual(d.rowLabel, "Free")
                XCTAssertNil(d.planTitle)
                XCTAssertFalse(d.storeKitLeads)
            }
        }
    }

    func testRowAndScreenAgreeWithTheEntitlement() {
        for server in [PlusMembership.free, nil] as [PlusMembership?] {
            for active in [false, true] {
                for refused in [false, true] {
                    let d = display(server, active: active, refused: refused)
                    let member = PlusEntitlement.isMember(server: server, storeKitActive: active,
                                                          storeKitRefused: refused, now: now)
                    XCTAssertEqual(d.shape == .paid, member)
                    XCTAssertEqual(d.rowLabel == "Free", !member)
                    XCTAssertEqual(PlusSettingsView.shape(server, storeKitActive: active, storeKitRefused: refused,
                                                          now: now), d.shape)
                }
            }
        }
    }

    func testFreshPurchaseNamesStoreKitsPlan() {
        let d = display(.free, active: true, refused: false)
        XCTAssertEqual(d.shape, .paid)
        XCTAssertTrue(d.storeKitLeads)
        XCTAssertEqual(d.rowLabel, SubscriptionStore.Plan.yearly.title)
    }

    func testServerMemberNamesTheServersPlan() {
        let monthly = PlusMembership(status: .plus, expiresAt: now + 86_400 * 20, foundingNumber: nil,
                                     foundingSince: nil, showBadges: true, inTrial: false, willRenew: true,
                                     productID: SubscriptionPlanID.monthly)
        let d = display(monthly, active: true, refused: false)
        XCTAssertFalse(d.storeKitLeads)
        XCTAssertEqual(d.rowLabel, SubscriptionStore.Plan.monthly.title)
        XCTAssertEqual(display(.simulated("founding", now: now), active: true, refused: true).rowLabel, "Founding")
    }

    func testRefusalSurvivesARelaunch() {
        let defaults = UserDefaults(suiteName: "PlusDisplayTests")!
        defaults.removePersistentDomain(forName: "PlusDisplayTests")
        let account = UUID()
        var memory = PlusRefusalMemory()
        memory.refused(.otherAccount, account: account)
        memory.save(to: defaults)
        XCTAssertTrue(PlusRefusalMemory.load(from: defaults).applies(to: account))
        memory.forget()
        memory.save(to: defaults)
        XCTAssertFalse(PlusRefusalMemory.load(from: defaults).applies(to: account))
    }
}
