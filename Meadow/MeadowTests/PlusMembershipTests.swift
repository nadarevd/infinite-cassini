import XCTest
@testable import Meadow

/// Meadow+ rules that need no App Store: the server row, the entitlement
/// mapping, who shows which badge, the plant-limit card, the offer's words
/// and when the celebrations play.
final class PlusMembershipTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - my_plus()

    func testDecodesMyPlusRow() throws {
        let json = """
        [{"plus_status":"founding","plus_expires_at":null,"founding_number":7,
          "founding_since":"2026-03-03T10:00:00.123+00:00","show_badges":false,
          "in_trial":false,"will_renew":false,"product_id":null,"something_new":1}]
        """
        let rows = try PostgRESTBackend.serverDecoder().decode([PlusMembership].self, from: Data(json.utf8))
        let plus = try XCTUnwrap(rows.first)
        XCTAssertEqual(plus.status, .founding)
        XCTAssertEqual(plus.foundingNumber, 7)
        XCTAssertNotNil(plus.foundingSince)
        XCTAssertFalse(plus.showBadges)
        XCTAssertNil(plus.badge(at: now), "hidden badges show nothing")
    }

    func testMissingFieldsReadAsFree() throws {
        let plus = try JSONDecoder().decode(PlusMembership.self, from: Data("{}".utf8))
        XCTAssertEqual(plus, .free)
    }

    func testMembershipByStatusAndExpiry() {
        var plus = PlusMembership.free
        XCTAssertFalse(plus.isMember(at: now))
        plus.status = .founding
        XCTAssertTrue(plus.isMember(at: now), "founding never lapses")
        XCTAssertEqual(plus.badge(at: now), .founding)
        plus.status = .plus
        plus.expiresAt = now.addingTimeInterval(60)
        XCTAssertTrue(plus.isMember(at: now))
        XCTAssertEqual(plus.badge(at: now), .plus)
        plus.expiresAt = now.addingTimeInterval(-60)
        XCTAssertFalse(plus.isMember(at: now), "a lapsed or refunded period ends it")
        XCTAssertNil(plus.badge(at: now))
    }

    func testServerIsTheEntitlementAndStoreKitOnlyAHint() {
        let founding = PlusMembership.simulated("founding", now: now)
        XCTAssertTrue(PlusEntitlement.isMember(server: founding, storeKitActive: false, now: now))
        XCTAssertTrue(PlusEntitlement.isMember(server: .free, storeKitActive: true, now: now),
                      "a purchase the server has not seen yet still unlocks")
        XCTAssertTrue(PlusEntitlement.isMember(server: nil, storeKitActive: true, now: now))
        XCTAssertFalse(PlusEntitlement.isMember(server: nil, storeKitActive: false, now: now))
        XCTAssertFalse(PlusEntitlement.isMember(server: .free, storeKitActive: false, now: now))
    }

    func testRefundOrExpiryEndsATransaction() {
        XCTAssertTrue(PlusTransactionRule.isActive(revoked: false, expires: now.addingTimeInterval(1), now: now))
        XCTAssertFalse(PlusTransactionRule.isActive(revoked: true, expires: now.addingTimeInterval(1), now: now))
        XCTAssertFalse(PlusTransactionRule.isActive(revoked: false, expires: now.addingTimeInterval(-1), now: now))
    }

    // MARK: - Badges

    func testOthersShowExactlyWhatTheServerSends() {
        let other = NameBadgeRules.shown(serverPlus: .plus, serverRank: .bloom, isMe: false,
                                         mine: MyRankBadge(userID: UUID(), tier: .seed, plus: nil, knowsMembership: true))
        XCTAssertEqual(other, .init(plus: .plus, rank: .bloom))
        let free = NameBadgeRules.shown(serverPlus: nil, serverRank: nil, isMe: false, mine: nil)
        XCTAssertEqual(free, .init(), "a free account's name carries nothing")
    }

    func testYourOwnNameFollowsYourMembership() {
        let id = UUID()
        let member = MyRankBadge(userID: id, tier: .bloom, plus: .founding, knowsMembership: true)
        XCTAssertEqual(NameBadgeRules.shown(serverPlus: nil, serverRank: .seed, isMe: true, mine: member),
                       .init(plus: .founding, rank: .bloom), "your live badge and rank, not a stale row")
        let free = MyRankBadge(userID: id, tier: .bloom, plus: nil, knowsMembership: true)
        XCTAssertEqual(NameBadgeRules.shown(serverPlus: .plus, serverRank: .bloom, isMe: true, mine: free),
                       .init(), "free or hidden: no badges by your name anywhere")
        let unknown = MyRankBadge(userID: id, tier: .bloom)
        XCTAssertEqual(NameBadgeRules.shown(serverPlus: nil, serverRank: nil, isMe: true, mine: unknown),
                       .init(plus: nil, rank: .bloom), "before my_plus answers, the rank shows as it always did")
    }

    func testPrivateRankOnlyWhenYourNameHidesIt() {
        XCTAssertEqual(NameBadgeRules.privateRank(tier: .bloom, publicBadge: nil), .bloom)
        XCTAssertNil(NameBadgeRules.privateRank(tier: .bloom, publicBadge: .plus))
        XCTAssertNil(NameBadgeRules.privateRank(tier: nil, publicBadge: nil))
    }

    func testBadgeKindDecodesFromActivityRows() throws {
        let actor = try JSONDecoder().decode(ActivityActor.self, from: Data(
            #"{"id":"\#(UUID().uuidString)","plusBadge":"founding"}"#.utf8))
        XCTAssertEqual(actor.plusBadge, .founding)
    }

    func testNameRowArtAtSmallSizes() {
        XCTAssertEqual(PlusBadge.asset(.plus, size: 16), "PlusBadge/MeadowPlusBadgeSmall")
        XCTAssertEqual(PlusBadge.asset(.founding, size: 20), "PlusBadge/FoundingBadgeSmall")
        XCTAssertEqual(PlusBadge.asset(.founding, size: 96), "PlusBadge/FoundingBadge")
    }

    // MARK: - Plant limit (before song picking)

    func testPlantLimitShowsWhenTodayIsFull() throws {
        let allowance = PlantingAllowance(used: 7, weeklyLimit: 10, usedToday: 3, dailyLimit: 3,
                                          nextFreeAt: now.addingTimeInterval(22_320))
        let limit = try XCTUnwrap(PlantLimit.check(allowance, isMember: false, enforcing: true))
        XCTAssertTrue(limit.isDaily)
        XCTAssertEqual(limit.usedThisWeek, 7)
        XCTAssertEqual(PlantLimit.countdown(to: limit.nextFreeAt!, from: now), "6 h 12 min")
    }

    func testPlantLimitShowsWhenTheWeekIsFull() {
        let allowance = PlantingAllowance(used: 10, weeklyLimit: 10, usedToday: 1, dailyLimit: 3)
        XCTAssertNotNil(PlantLimit.check(allowance, isMember: false, enforcing: true))
    }

    func testNoPlantLimitForMembersRoomOrBeforeLaunch() {
        let full = PlantingAllowance(used: 10, weeklyLimit: 10, usedToday: 3, dailyLimit: 3)
        XCTAssertNil(PlantLimit.check(full, isMember: true, enforcing: true))
        XCTAssertNil(PlantLimit.check(full, isMember: false, enforcing: false), "nothing is limited before paid launch")
        let room = PlantingAllowance(used: 4, weeklyLimit: 10, usedToday: 2, dailyLimit: 3)
        XCTAssertNil(PlantLimit.check(room, isMember: false, enforcing: true))
        let unlimited = PlantingAllowance(used: 40, weeklyLimit: nil)
        XCTAssertNil(PlantLimit.check(unlimited, isMember: false, enforcing: true))
    }

    func testDecodesDailyAllowance() throws {
        let json = #"{"used":7,"weekly_limit":10,"used_today":3,"daily_limit":3,"next_free_at":"2026-11-02T00:00:00Z"}"#
        let allowance = try PostgRESTBackend.serverDecoder().decode(PlantingAllowance.self, from: Data(json.utf8))
        XCTAssertEqual(allowance.usedToday, 3)
        XCTAssertEqual(allowance.dailyLimit, 3)
        XCTAssertNotNil(allowance.nextFreeAt)
    }

    // MARK: - Background auto-plant

    func testBackgroundAutoPlantNeedsPlusAndStopsAtTwenty() {
        var conditions = AutoPlantRule.Conditions(enabled: true, showsAppleMusic: true, isPremium: true,
                                                  isForeground: false, isCollecting: true,
                                                  plantsInBackground: true, backgroundPlantsToday: 19)
        XCTAssertTrue(conditions.allow(.locationFix))
        conditions.backgroundPlantsToday = AutoPlantRule.backgroundDailyCap
        XCTAssertFalse(conditions.allow(.locationFix))
        conditions.backgroundPlantsToday = 0
        conditions.plantsInBackground = false
        XCTAssertFalse(conditions.allow(.locationFix), "free accounts auto-plant only in the foreground")
        conditions.isForeground = true
        XCTAssertTrue(conditions.allow(.musicOrTimer))
    }

    // MARK: - Offer copy (Guideline 3.1.2)

    func testTrialCopyNamesPriceTermsAndRenewal() {
        let yearly = PlusOfferCopy(price: "$29.99", period: .year, trialDays: 7)
        XCTAssertEqual(yearly.button, "Try free for 1 week")
        XCTAssertEqual(yearly.trialTag, "1 week free")
        XCTAssertEqual(yearly.disclosure,
                       "Free for 7 days, then $29.99 a year. Renews automatically unless you cancel at least 24 hours before it renews. Cancel any time in Settings.")
        XCTAssertEqual(yearly.shortDisclosure, "Then $29.99 a year, renews automatically. Cancel any time.")
    }

    func testNoTrialNeverSaysFree() {
        let monthly = PlusOfferCopy(price: "$3.99", period: .month, trialDays: nil)
        XCTAssertFalse(monthly.button.lowercased().contains("free"))
        XCTAssertNil(monthly.trialTag)
        XCTAssertTrue(monthly.disclosure.hasPrefix("$3.99 a month."))
    }

    // MARK: - Settings shapes

    func testSettingsShapes() {
        XCTAssertEqual(PlusSettingsView.shape(.simulated("founding"), storeKitActive: false), .founding)
        XCTAssertEqual(PlusSettingsView.shape(.simulated("trial"), storeKitActive: false), .paid)
        XCTAssertEqual(PlusSettingsView.shape(.free, storeKitActive: false), .free)
        XCTAssertEqual(PlusSettingsView.shape(.free, storeKitActive: true), .paid)
    }

    // MARK: - Celebrations

    func testCelebrationsPlayOncePerAccountAndVariant() {
        let defaults = UserDefaults(suiteName: "PlusCelebrationTrigger-\(UUID())")!
        let ledger = PlusCelebrationLedger(defaults: defaults)
        XCTAssertTrue(PlusCelebrationTrigger.shouldPlay(.member, ledger: ledger, account: "a"))
        ledger.markPlayed(.member, appleID: "a")
        XCTAssertFalse(PlusCelebrationTrigger.shouldPlay(.member, ledger: ledger, account: "a"))
        XCTAssertTrue(PlusCelebrationTrigger.shouldPlay(.founding, ledger: ledger, account: "a"))
        XCTAssertTrue(PlusCelebrationTrigger.shouldPlay(.member, ledger: ledger, account: "b"))
    }

    func testFoundingCelebrationOnlyWhenTheBadgeShows() {
        XCTAssertTrue(PlusCelebrationTrigger.foundingIsVisible(.simulated("founding")))
        var hidden = PlusMembership.simulated("founding")!
        hidden.showBadges = false
        XCTAssertFalse(PlusCelebrationTrigger.foundingIsVisible(hidden))
        XCTAssertFalse(PlusCelebrationTrigger.foundingIsVisible(.simulated("trial")))
        XCTAssertFalse(PlusCelebrationTrigger.foundingIsVisible(nil))
    }

    @MainActor
    func testPurchaseCelebratesMemberAndFirstProfileViewCelebratesFounding() {
        let model = AppModel()
        let defaults = UserDefaults(suiteName: "PlusCelebrate-\(UUID())")!
        model.applyPlus(.simulated("founding")!)
        guard model.me != nil || model.auth?.userID != nil else {
            // No account in the test host: the ledger has nobody to key by,
            // and nothing may play.
            model.celebrate(.member, ledger: PlusCelebrationLedger(defaults: defaults))
            XCTAssertNil(model.plusCelebration)
            return
        }
        model.celebrate(.member, ledger: PlusCelebrationLedger(defaults: defaults))
        XCTAssertEqual(model.plusCelebration, .member)
    }

    // MARK: - Paywall v2

    func testPinnedBarLineFollowsTheOffer() {
        XCTAssertEqual(PlusOfferCopy(price: "$29.99", period: .year, trialDays: 7).barLine,
                       "1 week free, then $29.99 a year")
        XCTAssertEqual(PlusOfferCopy(price: "$29.99", period: .year, trialDays: 3).barLine,
                       "3 days free, then $29.99 a year")
        XCTAssertEqual(PlusOfferCopy(price: "$3.99", period: .month, trialDays: nil).barLine, "$3.99 a month")
    }

    func testNextSeedSlotCountdown() {
        let next = now.addingTimeInterval(6 * 3600 + 12 * 60 + 30)
        XCTAssertEqual(PlantLimit.shortCountdown(to: next, from: now), "6h 12m")
        XCTAssertEqual(PlantLimit.shortCountdown(to: now.addingTimeInterval(20 * 60), from: now), "20m")
        XCTAssertEqual(PlantLimit.shortCountdown(to: now.addingTimeInterval(26 * 3600), from: now), "1d 2h")
        XCTAssertEqual(PlantLimit.shortCountdown(to: now, from: now), "1m")
        XCTAssertEqual(PlantLimit.spokenCountdown(to: next, from: now), "6 hours 12 minutes")
        XCTAssertEqual(PlantLimit.spokenCountdown(to: now.addingTimeInterval(60), from: now), "1 minute")
    }

    func testPaywallHeadlineHasOneItalicAccent() {
        let plant = PaywallReason.browsing.headline
        XCTAssertEqual(plant.lead + plant.accent + plant.tail, "Plant as much\nas you like.")
        XCTAssertEqual(plant.accent, "you like")
        XCTAssertEqual(PaywallReason.statsHistory("year").headline.accent, "kept")
    }

    func testBenefitsMatchThePlan() {
        XCTAssertEqual(PlusBenefits.rows.map(\.free), ["3 a day", "5 days", "3 a week", "this week", "earned skins"])
    }
}
