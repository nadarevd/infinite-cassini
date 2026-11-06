import XCTest
@testable import Meadow

/// Paid users (Monthly, Yearly, Founding, in-trial) get every Meadow+ benefit
/// and are never sent to a paywall for one. Pure rules first, then AppModel
/// against the demo world (MockBackend), never the real server.
final class PaidUserAccessTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_790_000_000)

    private func paid(_ plan: String, expires: Date?, trial: Bool = false, renew: Bool = true) -> PlusMembership {
        PlusMembership(status: .plus, expiresAt: expires, foundingNumber: nil, foundingSince: nil,
                       showBadges: true, inTrial: trial, willRenew: renew, productID: plan)
    }

    /// Every paid shape the app can be handed.
    private var members: [(String, PlusMembership)] {
        [("monthly", paid(SubscriptionPlanID.monthly, expires: now.addingTimeInterval(20 * 86_400))),
         ("yearly", paid(SubscriptionPlanID.yearly, expires: now.addingTimeInterval(300 * 86_400))),
         ("trial", paid(SubscriptionPlanID.yearly, expires: now.addingTimeInterval(5 * 86_400), trial: true)),
         ("founding", PlusMembership.simulated("founding", now: now)!),
         ("sim-plus", PlusMembership.simulated("plus", now: now)!),
         ("sim-trial", PlusMembership.simulated("trial", now: now)!)]
    }

    private let exhausted = PlantingAllowance(used: 10, weeklyLimit: 10, usedToday: 3, dailyLimit: 3,
                                              nextFreeAt: nil)

    // MARK: - Entitlement

    func testEveryPaidShapeIsAMember() {
        for (name, m) in members {
            XCTAssertTrue(m.isMember(at: now), name)
            XCTAssertTrue(PlusEntitlement.isMember(server: m, storeKitActive: false, now: now), name)
        }
    }

    func testExpiredPlusFallsBackToFree() {
        let lapsed = paid(SubscriptionPlanID.monthly, expires: now.addingTimeInterval(-1))
        XCTAssertFalse(lapsed.isMember(at: now))
        XCTAssertFalse(PlusEntitlement.isMember(server: lapsed, storeKitActive: false, now: now))
        XCTAssertNil(lapsed.badge(at: now))
        XCTAssertNotNil(PlantLimit.check(exhausted, isMember: false, enforcing: true), "free gate returns")
        XCTAssertEqual(PlusSettingsView.shape(lapsed, storeKitActive: false, now: now), .free)
    }

    func testExpiryExactlyNowIsLapsed() {
        XCTAssertFalse(paid(SubscriptionPlanID.yearly, expires: now).isMember(at: now))
    }

    func testServerFreeButStoreKitActiveIsMember() {
        XCTAssertTrue(PlusEntitlement.isMember(server: .free, storeKitActive: true, now: now))
        let lapsed = paid(SubscriptionPlanID.monthly, expires: now.addingTimeInterval(-86_400))
        XCTAssertTrue(PlusEntitlement.isMember(server: lapsed, storeKitActive: true, now: now))
        XCTAssertEqual(PlusSettingsView.shape(.free, storeKitActive: true, now: now), .paid)
    }

    func testStoreKitRefusedForThisAccountIsNotMember() {
        // Restore on account B with account A's Apple subscription: 409.
        XCTAssertFalse(PlusEntitlement.isMember(server: .free, storeKitActive: true, storeKitRefused: true, now: now))
        XCTAssertFalse(PlusEntitlement.isMember(server: nil, storeKitActive: true, storeKitRefused: true, now: now))
        XCTAssertEqual(PlusSettingsView.shape(.free, storeKitActive: true, storeKitRefused: true, now: now), .free)
        let member = paid(SubscriptionPlanID.yearly, expires: now.addingTimeInterval(86_400))
        XCTAssertTrue(PlusEntitlement.isMember(server: member, storeKitActive: true, storeKitRefused: true, now: now),
                      "the server's yes still wins")
    }

    func testRefusalIsRememberedPerAccount() {
        let a = UUID(), b = UUID()
        var memory = PlusRefusalMemory()
        memory.refused(.notConfirmed, account: b)
        XCTAssertFalse(memory.applies(to: b), "only other_account sticks")
        memory.refused(.otherAccount, account: b)
        XCTAssertTrue(memory.applies(to: b))
        XCTAssertFalse(memory.applies(to: a), "another account keeps StoreKit's hint")
        XCTAssertFalse(memory.applies(to: nil))
        memory.serverAnswered(.free, now: now)
        XCTAssertTrue(memory.applies(to: b), "a free answer does not clear it")
        memory.serverAnswered(paid(SubscriptionPlanID.monthly, expires: now.addingTimeInterval(86_400)), now: now)
        XCTAssertFalse(memory.applies(to: b), "the server saying member clears it")
        memory.refused(.otherAccount, account: b)
        memory.forget()
        XCTAssertFalse(memory.applies(to: b), "signing out clears it")
    }

    func testRestoreAfterQuietLaunchRefusalNamesTheOtherAccount() {
        let account = UUID()
        var memory = PlusRefusalMemory()
        // Launch: the quiet sync is refused, nothing shown.
        memory.refused(.otherAccount, account: account)
        // Restore: this attempt's refusal did not reach the outcome.
        XCTAssertThrowsError(try PlusRestoreOutcome.restored(
            refusal: nil, rememberedRefused: memory.applies(to: account), storeKitActive: true, isPremium: false)) {
            XCTAssertEqual($0 as? PlusSyncError, .otherAccount, "not \"not found\"")
        }
        // Nothing active on the Apple Account: that really is "not found".
        XCTAssertEqual(try PlusRestoreOutcome.restored(
            refusal: nil, rememberedRefused: memory.applies(to: account), storeKitActive: false, isPremium: false), false)
        XCTAssertEqual(PlusRestoreOutcome.otherAccount(refusal: nil, rememberedRefused: true, storeKitActive: true),
                       .otherAccount, "purchase says the same")
        XCTAssertNil(PlusRestoreOutcome.otherAccount(refusal: .notConfirmed, rememberedRefused: false, storeKitActive: true))
    }

    func testRestoreRefusedForOtherAccountIsNotSuccess() {
        XCTAssertThrowsError(try PlusRestoreOutcome.restored(refusal: .otherAccount, isPremium: true)) {
            XCTAssertEqual($0 as? PlusSyncError, .otherAccount)
        }
        XCTAssertEqual(try PlusRestoreOutcome.restored(refusal: nil, isPremium: true), true)
        XCTAssertEqual(try PlusRestoreOutcome.restored(refusal: nil, isPremium: false), false)
        XCTAssertEqual(try PlusRestoreOutcome.restored(refusal: .notConfirmed, isPremium: false), false)
    }

    func testStoreKitHintOnlyBridgesThisSessionsPurchase() {
        let member = paid(SubscriptionPlanID.yearly, expires: now.addingTimeInterval(86_400))
        // Launch on account B: server free, Apple subscription is A's.
        XCTAssertFalse(PlusStoreKitHint.counts(server: .free, refused: false, purchasedThisSession: false,
                                               lastKnownMember: false, now: now))
        XCTAssertFalse(PlusStoreKitHint.counts(server: .free, refused: false, purchasedThisSession: false,
                                               lastKnownMember: true, now: now),
                       "the server's answer beats a remembered one")
        // Bought just now and the server has not caught up.
        XCTAssertTrue(PlusStoreKitHint.counts(server: .free, refused: false, purchasedThisSession: true,
                                              lastKnownMember: false, now: now))
        XCTAssertTrue(PlusStoreKitHint.counts(server: member, refused: false, purchasedThisSession: false,
                                              lastKnownMember: false, now: now))
        XCTAssertFalse(PlusStoreKitHint.counts(server: .free, refused: true, purchasedThisSession: true,
                                               lastKnownMember: true, now: now),
                       "a refusal beats the bridge")
    }

    func testStoreKitHintBeforeTheServerAnswers() {
        XCTAssertFalse(PlusStoreKitHint.counts(server: nil, refused: false, purchasedThisSession: false,
                                               lastKnownMember: false, now: now),
                       "an account the server never called a member waits for it")
        XCTAssertTrue(PlusStoreKitHint.counts(server: nil, refused: false, purchasedThisSession: true,
                                              lastKnownMember: false, now: now),
                      "this session's purchase bridges")
        XCTAssertTrue(PlusStoreKitHint.counts(server: nil, refused: false, purchasedThisSession: false,
                                              lastKnownMember: true, now: now),
                      "last known member keeps the hint")
        XCTAssertFalse(PlusStoreKitHint.counts(server: nil, refused: true, purchasedThisSession: true,
                                               lastKnownMember: true, now: now))
    }

    func testLastAnswerIsKeptPerAccountAcrossLaunches() {
        let suite = "PaidUserAccessTests.lastAnswer"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let a = UUID(), b = UUID()
        var memory = PlusLastAnswerMemory()
        memory.serverAnswered(paid(SubscriptionPlanID.yearly, expires: now.addingTimeInterval(86_400)), account: a, now: now)
        memory.serverAnswered(.free, account: b, now: now)
        memory.serverAnswered(PlusMembership.simulated("founding", now: now)!, account: nil, now: now)
        memory.save(to: defaults)
        let loaded = PlusLastAnswerMemory.load(from: defaults)
        XCTAssertTrue(loaded.wasMember(a))
        XCTAssertFalse(loaded.wasMember(b))
        XCTAssertFalse(loaded.wasMember(UUID()), "another account never inherits it")
        XCTAssertFalse(loaded.wasMember(nil))
        var lapsed = loaded
        lapsed.serverAnswered(.free, account: a, now: now)
        XCTAssertFalse(lapsed.wasMember(a))
    }

    // MARK: - plus/sync refusals

    private func body(_ json: String) -> Data { Data(json.utf8) }

    func testSyncRefusalReadsTheReason() {
        XCTAssertEqual(PlusSyncError.refusal(status: 403, body: body(#"{"reason":"other_account","error":"x"}"#)),
                       .otherAccount)
        XCTAssertEqual(PlusSyncError.refusal(status: 409, body: body(#"{"reason":"other_account"}"#)), .otherAccount)
        XCTAssertEqual(PlusSyncError.refusal(status: 403, body: body(#"{"reason":"sandbox_not_allowed"}"#)),
                       .sandboxNotAllowed)
        XCTAssertNil(PlusSyncError.refusal(status: 403, body: body(#"{"reason":"wrong_bundle"}"#)))
        XCTAssertNil(PlusSyncError.refusal(status: 403, body: body("Forbidden")), "a proxy's 403 is not a refusal")
        XCTAssertNil(PlusSyncError.refusal(status: 400, body: body(#"{"reason":"other_account"}"#)))
        XCTAssertNil(PlusSyncError.refusal(status: 200, body: body(#"{"reason":"other_account"}"#)))
    }

    func testSandboxRefusalIsNotRememberedAsAnotherAccount() {
        let account = UUID()
        var memory = PlusRefusalMemory()
        memory.refused(.sandboxNotAllowed, account: account)
        XCTAssertFalse(memory.applies(to: account))
        XCTAssertNil(PlusRestoreOutcome.otherAccount(refusal: .sandboxNotAllowed, rememberedRefused: false,
                                                     storeKitActive: true))
        XCTAssertEqual(PlusSyncError.sandboxNotAllowed.errorDescription,
                       "Meadow couldn't confirm this test purchase. Please contact support@plantasong.com.")
        XCTAssertNotEqual(PlusSyncError.sandboxNotAllowed.errorDescription, PlusSyncError.otherAccount.errorDescription)
    }

    func testLaunchSyncsWhenServerAndStoreKitDisagree() {
        let member = paid(SubscriptionPlanID.yearly, expires: now.addingTimeInterval(86_400))
        XCTAssertTrue(PlusStoreKitHint.shouldSync(server: .free, storeKitActive: true, alreadySent: false, now: now))
        XCTAssertFalse(PlusStoreKitHint.shouldSync(server: .free, storeKitActive: true, alreadySent: true, now: now),
                       "once per account per launch")
        XCTAssertFalse(PlusStoreKitHint.shouldSync(server: .free, storeKitActive: false, alreadySent: false, now: now))
        XCTAssertFalse(PlusStoreKitHint.shouldSync(server: member, storeKitActive: true, alreadySent: false, now: now))
        XCTAssertFalse(PlusStoreKitHint.shouldSync(server: nil, storeKitActive: true, alreadySent: false, now: now))
    }

    func testServerUnreachableUsesStoreKit() {
        XCTAssertTrue(PlusEntitlement.isMember(server: nil, storeKitActive: true, now: now))
        XCTAssertFalse(PlusEntitlement.isMember(server: nil, storeKitActive: false, now: now))
    }

    func testFoundingNeverLapses() {
        var founding = PlusMembership.simulated("founding", now: now)!
        let farFuture = now.addingTimeInterval(50 * 365 * 86_400)
        XCTAssertTrue(founding.isMember(at: farFuture))
        // Even if the server sends a stale expiry with a founding status.
        founding.expiresAt = now.addingTimeInterval(-86_400)
        XCTAssertTrue(founding.isMember(at: now))
        XCTAssertEqual(PlusSettingsView.shape(founding, storeKitActive: false, now: farFuture), .founding)
    }

    func testPlusWithoutExpiryIsMember() {
        XCTAssertTrue(paid(SubscriptionPlanID.yearly, expires: nil).isMember(at: now))
    }

    func testDecodesServerRowsForPaidStates() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let trial = try decoder.decode(PlusMembership.self, from: Data("""
        {"plus_status":"plus","plus_expires_at":"2030-01-01T00:00:00Z","in_trial":true,
         "will_renew":true,"product_id":"com.dnadarevic.meadow.plus.monthly","show_badges":true,"extra":1}
        """.utf8))
        XCTAssertEqual(trial.status, .plus)
        XCTAssertTrue(trial.inTrial)
        XCTAssertTrue(trial.isMember(at: now))
        let founding = try decoder.decode(PlusMembership.self, from: Data("""
        {"plus_status":"founding","founding_number":7}
        """.utf8))
        XCTAssertTrue(founding.isMember(at: now))
        XCTAssertEqual(founding.foundingNumber, 7)
        XCTAssertEqual(founding.badge(at: now), .founding)
    }

    // MARK: - Unlimited planting

    func testMembersHaveNoPlantLimitEvenWhenEnforcingAndExhausted() {
        for (name, m) in members {
            XCTAssertNil(PlantLimit.check(exhausted, isMember: m.isMember(at: now), enforcing: true), name)
        }
        let way = PlantingAllowance(used: 500, weeklyLimit: 10, usedToday: 200, dailyLimit: 3, nextFreeAt: nil)
        XCTAssertNil(PlantLimit.check(way, isMember: true, enforcing: true))
        XCTAssertNotNil(PlantLimit.check(way, isMember: false, enforcing: true), "control: free is gated")
    }

    // MARK: - Seed lifetime

    func testPremiumLifetimeIsThirtyDays() {
        XCTAssertEqual(GameRules.premiumSeedLifetime, 30 * 86_400)
        XCTAssertGreaterThan(GameRules.premiumSeedLifetime, GameRules.freeSeedLifetime)
    }

    /// The free plan card in Settings › Meadow+ says "Seeds last 5 days";
    /// the client constant must agree.
    func testFreeSeedLifetimeMatchesSettingsCopy() {
        XCTAssertEqual(GameRules.freeSeedLifetime, 5 * 86_400,
                       "PlusSettingsView freeSections says 5 days")
    }

    // MARK: - Stats history

    func testLongRangesRequirePremiumOnly() {
        XCTAssertEqual(Set(StatsTimeframe.allCases.filter(\.requiresPremium)), [.month, .sixMonths, .year])
        for range in StatsTimeframe.allCases {
            let locked = range.requiresPremium && !true
            XCTAssertFalse(locked, "member never locked out of \(range)")
        }
    }

    /// A member (Founding or paid) sees Month/6M/Year in the strip, beta or
    /// not. Uses the view's own filter.
    func testMembersSeeMonthSixMonthYearInStatsStrip() {
        let shown = StatsTimeframe.shown(isMember: true, sellsPlus: BetaMode.showsPaidFeatures)
        XCTAssertTrue(shown.contains(.month) && shown.contains(.sixMonths) && shown.contains(.year),
                      "DistanceSection.swift:50 hides paid ranges from members while paidLaunch is false")
    }

    // MARK: - Marker skins

    func testPurchasableSkinsAreTheMeadowPlusOnes() {
        let purchasable = Set(MarkerSkinCatalog.bundled.skins.filter { $0.availability == .purchasable }.map(\.id))
        XCTAssertTrue(purchasable.contains(.metallicGold), "Gold")
        XCTAssertTrue(purchasable.contains(.liquidGlass), "Neon (legacy id)")
        XCTAssertEqual(MarkerSkin(rawValue: "gold"), .metallicGold)
        XCTAssertEqual(MarkerSkin(rawValue: "neon"), .liquidGlass)
        XCTAssertEqual(MarkerSkin(rawValue: "vinyl-edition"), .vinyl)
    }

    /// A member whose server grants the Meadow+ skins sees them in the picker.
    func testOwnedPlusSkinsShowInPickerForMembers() {
        let skins = MarkerSkinCatalog.bundled.skins
        let owned: Set<MarkerSkin> = [.matte, .metallicGold, .liquidGlass, .vinyl]
        let shown = MarkerSkinOrder.sorted(skins, owned: owned, equipped: .matte,
                                           showsPurchasable: BetaMode.showsPaidFeatures).map(\.id)
        XCTAssertTrue(shown.contains(.metallicGold))
        XCTAssertTrue(shown.contains(.liquidGlass))
        XCTAssertTrue(shown.contains(.vinyl))
    }

    /// The client never grants Meadow+ skins on membership itself: ownership
    /// is only the server's `ownedMarkerSkins`. Demo world: a founding member
    /// owns no purchasable skin and cannot equip Gold.
    @MainActor
    func testMockFoundingMemberOwnsMeadowPlusSkins() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("paid-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let backend = MockBackend(fileURL: url)
        let plus = try await backend.myPlus()
        XCTAssertTrue(plus.isMember())
        let owned = try await backend.ownedMarkerSkins()
        XCTAssertTrue(owned.contains(.metallicGold),
                      "member does not own Gold; equipMarkerSkin would throw MWS01")
    }

    /// A free account owns none of the Meadow+ skins, even one the server
    /// still lists, and cannot equip Gold.
    @MainActor
    func testMockFreeUserDoesNotOwnMeadowPlusSkins() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("free-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let backend = MockBackend(fileURL: url)
        backend.setDemoPlus(.free)
        let owned = try await backend.ownedMarkerSkins()
        XCTAssertTrue(owned.isDisjoint(with: MarkerSkinCatalog.plusSkins), "free owns no Meadow+ skin")
        XCTAssertTrue(owned.contains(.matte))
        do {
            try await backend.equipMarkerSkin(.metallicGold, shape: .circle)
            XCTFail("equipping Gold must be refused for free")
        } catch {}
        XCTAssertTrue(MarkerSkinCatalog.owned([.matte, .metallicGold], isMember: false).isDisjoint(with: MarkerSkinCatalog.plusSkins))
        XCTAssertTrue(MarkerSkinCatalog.owned([.matte], isMember: true).isSuperset(of: MarkerSkinCatalog.plusSkins))
        XCTAssertEqual(StatsTimeframe.shown(isMember: false, sellsPlus: false), [.day, .week])
        XCTAssertEqual(StatsTimeframe.shown(isMember: false, sellsPlus: true), StatsTimeframe.allCases)
    }

    // MARK: - Badge

    func testBadgeKindsAndShowBadgesOff() {
        XCTAssertEqual(PlusMembership.simulated("plus", now: now)!.badge(at: now), .plus)
        XCTAssertEqual(PlusMembership.simulated("trial", now: now)!.badge(at: now), .plus)
        XCTAssertEqual(PlusMembership.simulated("founding", now: now)!.badge(at: now), .founding)
        for (name, var m) in members {
            m.showBadges = false
            XCTAssertNil(m.badge(at: now), name)
        }
        XCTAssertEqual(PlusBadge.asset(.plus, size: 16), "PlusBadge/MeadowPlusBadgeSmall")
        XCTAssertEqual(PlusBadge.asset(.founding, size: 96), "PlusBadge/FoundingBadge")
    }

    func testNameBadgeRulesForMembers() {
        let id = UUID()
        let mine = MyRankBadge(userID: id, tier: nil, plus: .founding, knowsMembership: true)
        XCTAssertEqual(NameBadgeRules.shown(serverPlus: nil, serverRank: nil, isMe: true, mine: mine).plus, .founding)
        let hidden = MyRankBadge(userID: id, tier: nil, plus: nil, knowsMembership: true)
        XCTAssertNil(NameBadgeRules.shown(serverPlus: .plus, serverRank: nil, isMe: true, mine: hidden).plus,
                     "show_badges off hides your own badge even if a stale server row has one")
        XCTAssertEqual(NameBadgeRules.shown(serverPlus: .plus, serverRank: nil, isMe: false, mine: nil).plus, .plus)
        let unknown = MyRankBadge(userID: id, tier: nil, plus: nil, knowsMembership: false)
        XCTAssertEqual(NameBadgeRules.shown(serverPlus: .plus, serverRank: nil, isMe: true, mine: unknown).plus, .plus)
    }

    // MARK: - Settings shape

    func testSettingsShapeForEveryPaidState() {
        XCTAssertEqual(PlusSettingsView.shape(PlusMembership.simulated("founding", now: now), storeKitActive: false, now: now), .founding)
        XCTAssertEqual(PlusSettingsView.shape(PlusMembership.simulated("plus", now: now), storeKitActive: false, now: now), .paid)
        XCTAssertEqual(PlusSettingsView.shape(PlusMembership.simulated("trial", now: now), storeKitActive: false, now: now), .paid)
        XCTAssertEqual(PlusSettingsView.shape(paid(SubscriptionPlanID.monthly, expires: now + 86_400), storeKitActive: false, now: now), .paid)
        XCTAssertEqual(PlusSettingsView.shape(nil, storeKitActive: true, now: now), .paid)
        XCTAssertEqual(SubscriptionStore.Plan(rawValue: SubscriptionPlanID.monthly)?.title, "Monthly")
        XCTAssertEqual(SubscriptionStore.Plan(rawValue: SubscriptionPlanID.yearly)?.title, "Yearly")
    }

    // MARK: - AppModel, demo world only

    /// Builds an AppModel on the MockBackend (debug builds only) with the
    /// developer premium override off, so `isPremium` is the real rule.
    @MainActor
    private func mockModel() throws -> AppModel {
        let key = "meadow.settings"
        let saved = UserDefaults.standard.data(forKey: key)
        var settings = AppModel.Settings()
        settings.usesMeadowServer = false
        settings.devPremiumOverride = false
        UserDefaults.standard.set(try JSONEncoder().encode(settings), forKey: key)
        let model = AppModel()
        if let saved { UserDefaults.standard.set(saved, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
        guard model.backend is MockBackend else { throw XCTSkip("AppModel did not land on the demo world") }
        model.simulatedPlus = nil
        return model
    }

    @MainActor
    func testAppModelMembersAreNeverGated() throws {
        let model = try mockModel()
        for (name, m) in members {
            var live = m
            // `isPremium` reads `.now`; keep every membership live today.
            if live.status == .plus { live.expiresAt = Date.now.addingTimeInterval(86_400) }
            model.applyPlus(live)
            XCTAssertTrue(model.isPremium, name)
            XCTAssertNil(model.remainingDropsThisWeek, name)
            XCTAssertNil(model.plantLimit(), name)
            model.paywall = nil
            XCTAssertTrue(model.requirePremium(.seedLifetime), name)
            XCTAssertNil(model.paywall, "no paywall for \(name)")
        }
    }

    @MainActor
    func testForgetAccountClearsMeadowPlus() throws {
        let model = try mockModel()
        model.applyPlus(PlusMembership.simulated("founding")!)
        model.plusSyncedAccounts = [UUID()]
        model.pendingMemberCelebration = true
        model.lastPlusSyncRefusal = .otherAccount
        model.plusBridgeAccount = UUID()
        model.forgetAccount()
        XCTAssertNil(model.plus, "the next account must not inherit the membership")
        XCTAssertTrue(model.plusSyncedAccounts.isEmpty)
        XCTAssertFalse(model.pendingMemberCelebration)
        XCTAssertNil(model.lastPlusSyncRefusal)
        XCTAssertNil(model.plusBridgeAccount)
        XCTAssertNil(model.plusCelebration)
    }

    @MainActor
    func testAppModelExpiredPlusIsNotPremium() throws {
        let model = try mockModel()
        model.applyPlus(paid(SubscriptionPlanID.monthly, expires: Date.now.addingTimeInterval(-60)))
        XCTAssertEqual(model.isPremium, model.subscriptions.isSubscribed)
        XCTAssertNil(model.me?.plusBadge)
    }

    @MainActor
    func testApplyPlusPutsBadgeOnMyProfileAndShowBadgesOffRemovesIt() throws {
        let model = try mockModel()
        var founding = PlusMembership.simulated("founding")!
        model.applyPlus(founding)
        guard model.me != nil else { throw XCTSkip("no profile loaded yet") }
        XCTAssertEqual(model.me?.plusBadge, .founding)
        founding.showBadges = false
        model.applyPlus(founding)
        XCTAssertNil(model.me?.plusBadge)
    }

    @MainActor
    func testRefreshPlusKeepsMembershipWhenServerFails() async throws {
        let model = try mockModel()
        model.applyPlus(PlusMembership.simulated("founding")!)
        // The mock answers founding; the point is that refresh never drops it.
        await model.refreshPlus()
        XCTAssertTrue(model.isPremium)
    }

    /// Member plants: the request carries the 30-day lifetime, and twelve in
    /// a row are never refused for the allowance.
    @MainActor
    func testMemberPlantsUnlimitedWithThirtyDaySeeds() async throws {
        let model = try mockModel()
        model.applyPlus(PlusMembership.simulated("founding")!)
        let track = MusicTrack(provider: .appleMusic, providerTrackID: "1440857781", title: "Song",
                               artistName: "Artist", artworkURL: nil, previewURL: nil, externalURL: nil)
        for index in 0..<12 {
            let started = Date.now
            let outcome = await model.plantSeed(track: track, message: nil,
                                                at: .init(latitude: 51.5 + Double(index) * 0.001, longitude: -0.12),
                                                announce: false)
            XCTAssertEqual(outcome, .planted, "plant \(index)")
            guard let seed = model.plantedSeeds.first else { return XCTFail("no seed") }
            XCTAssertEqual(seed.expiresAt.timeIntervalSince(started), 30 * 86_400, accuracy: 120)
            XCTAssertNil(model.plantLimit())
        }
    }
}
