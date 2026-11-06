import Foundation

/// The contextual Meadow+ sheets (Figma `Meadow/Meadow+` · 03).
enum MiniPaywall: Identifiable, Hashable {
    /// A season skin you do not wear yet (553:1533).
    case seasonSkin(MarkerSkin)
    /// The background auto-plant switch (553:1816).
    case backgroundAutoPlant
    /// A stats range past this week (553:1926).
    case stats

    var id: String {
        switch self {
        case .seasonSkin(let skin): return "skin-\(skin.rawValue)"
        case .backgroundAutoPlant: return "background"
        case .stats: return "stats"
        }
    }
}

/// Meadow+ membership: the server's answer, StoreKit's transactions handed
/// to it, the badge toggle and the one-off celebrations.
extension AppModel {

    /// Starts StoreKit and points its transactions at the server.
    func startStore() {
        subscriptions.onTransaction = { [weak self] jws in await self?.syncPlus(jws: jws) }
        subscriptions.onEntitlementChange = { [weak self] _ in
            // A changed entitlement is worth sending again.
            self?.plusSyncedAccounts = []
            Task { await self?.refreshPlus() }
        }
        // Ask to Buy approvals and other devices' purchases celebrate too;
        // the ledger still plays it once per account.
        // Only once the server has confirmed it: never celebrate a purchase
        // Meadow has not turned on.
        subscriptions.onRenewalChange = { [weak self] in
            Task { await self?.refreshPlusAfterRenewalChange() }
        }
        subscriptions.onNewSubscription = { [weak self] in
            guard let self, self.plus?.isMember() == true else { return }
            self.celebrate(.member)
        }
        subscriptions.start()
    }

    /// Asks the server for your membership. A server without `my_plus()`
    /// leaves it unknown, and the app behaves as it did before Meadow+.
    func refreshPlus() async {
        #if DEBUG
        if let simulatedPlus { applyPlus(simulatedPlus); return }
        #endif
        guard auth?.isSignedIn == true || isOnDemoWorld else { return }
        do {
            applyPlus(try await backend.myPlus())
            await syncStoreKitIfServerDisagrees()
        } catch MeadowBackendError.unsupported {
            plus = nil
        } catch {
            // Keep the last answer: a dropped connection must not take a
            // member's badge away, and the next launch or foreground asks again.
        }
    }

    /// Auto-renew changed in Apple's Manage Subscription. The server learns
    /// it from Apple's notification, which can trail StoreKit by seconds, so
    /// ask now and again shortly while the two still disagree.
    func refreshPlusAfterRenewalChange() async {
        for delay in [0, 4, 15, 45] {
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            await refreshPlus()
            guard let server = plus?.willRenew, subscriptions.isSubscribed,
                  server != subscriptions.willAutoRenew else { return }
        }
    }

    /// The server says free but StoreKit holds an active subscription: send
    /// it once per account per launch, so a subscription that belongs to
    /// another Meadow account is refused, and one that belongs here turns on.
    private func syncStoreKitIfServerDisagrees() async {
        guard let account = auth?.userID ?? me?.id,
              PlusStoreKitHint.shouldSync(server: plus, storeKitActive: subscriptions.isSubscribed,
                                          alreadySent: plusSyncedAccounts.contains(account)) else { return }
        plusSyncedAccounts.insert(account)
        // Quietly: a refusal here only keeps the account free, as the
        // server already says; nobody asked for anything at launch.
        quietPlusSyncs += 1
        defer { quietPlusSyncs -= 1 }
        await subscriptions.sendCurrentEntitlements()
    }

    /// One transaction to the server. Outside a purchase, silent on a
    /// network failure: the transaction stays current in StoreKit and the
    /// next launch, restore or renewal sends it again. During a purchase,
    /// `purchasePlus` reports any non-confirmation in its alert.
    func syncPlus(jws: String) async {
        guard auth?.isSignedIn == true || isOnDemoWorld else { return }
        do {
            applyPlus(try await backend.syncPlusTransaction(jws: jws))
        } catch let refusal as PlusSyncError {
            lastPlusSyncRefusal = refusal
            plusRefusal.refused(refusal, account: auth?.userID ?? me?.id)
            // The one refusal worth a word: it explains why Meadow+ is not on.
            if !isPurchasingPlus {
                toasts.show(refusal.localizedDescription, symbol: "person.crop.circle.badge.exclamationmark")
            }
        } catch {}
    }

    /// Purchase from any paywall. Celebrates a new membership once, and only
    /// when the server confirmed it; any other answer throws an honest error.
    func purchasePlus(_ plan: SubscriptionStore.Plan) async throws -> SubscriptionStore.PurchaseOutcome {
        let answersBefore = plusAnswers
        lastPlusSyncRefusal = nil
        quietPlusSyncs += 1
        defer { quietPlusSyncs -= 1 }
        let outcome = try await subscriptions.purchase(plan, account: auth?.userID ?? me?.id)
        switch outcome {
        case .subscribed:
            // Paid in this session: StoreKit bridges until the server answers.
            plusBridgeAccount = auth?.userID ?? me?.id
            guard PlusPurchaseCheck.serverConfirmed(answersBefore: answersBefore, answersAfter: plusAnswers,
                                                    membership: plus) else {
                // A refusal remembered from launch still names the reason.
                throw PlusRestoreOutcome.otherAccount(
                    refusal: lastPlusSyncRefusal, rememberedRefused: plusRefusal.applies(to: auth?.userID ?? me?.id),
                    storeKitActive: subscriptions.isSubscribed) ?? lastPlusSyncRefusal ?? PlusSyncError.notConfirmed
            }
            celebrate(.member)
        case .pending:
            toasts.show("Waiting for approval. Meadow+ starts as soon as it's given.", symbol: "clock")
        case .cancelled:
            // An Apple Account that already subscribes answers Subscribe with
            // Apple's "You're currently subscribed" and no new transaction.
            // When that subscription is not this account's, say why.
            await subscriptions.refreshEntitlement()
            let account = auth?.userID ?? me?.id
            if PlusPurchaseCheck.alreadySubscribedElsewhere(
                storeKitActive: subscriptions.isSubscribed, membership: plus,
                purchasedThisSession: account != nil && plusBridgeAccount == account) {
                await subscriptions.sendCurrentEntitlements()
                // The server's own refusal if it gave one (a sandbox
                // transaction names that instead), else the other account.
                if plus?.isMember() == true { return outcome }
                throw lastPlusSyncRefusal ?? PlusSyncError.otherAccount
            }
        }
        return outcome
    }

    /// Restore from any paywall or Settings; returns whether Meadow+ is on.
    /// A refusal for another account throws its message instead.
    func restorePlus() async throws -> Bool {
        lastPlusSyncRefusal = nil
        quietPlusSyncs += 1
        defer { quietPlusSyncs -= 1 }
        try await subscriptions.restore()
        await refreshPlus()
        return try PlusRestoreOutcome.restored(refusal: lastPlusSyncRefusal,
                                               rememberedRefused: plusRefusal.applies(to: auth?.userID ?? me?.id),
                                               storeKitActive: subscriptions.isSubscribed, isPremium: isPremium)
    }

    /// "Show badges by my name". Optimistic, with the rollback announced.
    func setShowBadges(_ show: Bool) async {
        guard var current = plus else { return }
        let before = current
        current.showBadges = show
        applyPlus(current)
        do {
            try await backend.setShowBadges(show)
        } catch {
            applyPlus(before)
            toasts.show("Couldn't change your badges. Try again.", symbol: "exclamationmark.triangle")
        }
    }

    // MARK: - Celebrations

    /// Plays a celebration once per account and variant.
    func celebrate(_ variant: PlusCelebration.Variant, ledger: PlusCelebrationLedger = .init()) {
        guard let account = celebrationAccount else {
            // Bought before the profile loaded: play once the account is known.
            if variant == .member { pendingMemberCelebration = true }
            return
        }
        guard PlusCelebrationTrigger.shouldPlay(variant, ledger: ledger, account: account) else { return }
        ledger.markPlayed(variant, appleID: account)
        plusCelebration = variant
    }

    /// Who the celebration ledger is kept for: the profile, else the session.
    private var celebrationAccount: String? {
        #if DEBUG
        if let testAccountID { return testAccountID.uuidString }
        #endif
        return me?.id.uuidString ?? auth?.userID?.uuidString
    }

    #if DEBUG
    /// Tests only: an account id for a test host with nobody signed in. Plays
    /// a celebration that was waiting for it, as a profile load would.
    func adoptAccountForTesting(_ id: UUID) {
        testAccountID = id
        if pendingMemberCelebration {
            pendingMemberCelebration = false
            celebrate(.member)
        }
    }
    #endif

    /// An existing beta member's first look at their Founding badge: on
    /// their own profile, where the badge is.
    func celebrateFoundingIfFirstView() {
        guard PlusCelebrationTrigger.foundingIsVisible(plus) else { return }
        celebrate(.founding)
    }

    // MARK: - Planting

    /// The plant-limit card to show instead of song search, if any.
    func plantLimit() -> PlantLimit? {
        PlantLimit.check(allowance, isMember: isPremium,
                         enforcing: PlantingAllowance.isEnforced)
    }

    /// "Plant this song" from the player: the same allowance check as the
    /// plant tab, so the card shows instead of the confirm step.
    func plantFromPlayer(_ track: MusicTrack) {
        if let limit = plantLimit() {
            plantLimitCard = limit
        } else {
            seedPlayer.planting = track
        }
    }
}

#if DEBUG
extension AppModel {
    /// `MEADOW_SCREEN=paywall-full|paywall-skin|paywall-background|
    /// paywall-stats|paywall-plant`, for screenshots.
    func openDebugPaywallIfAsked() {
        guard let screen = Self.debugScreen, screen.hasPrefix("paywall-") else { return }
        previewingPaywalls = true
        startStore()
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            switch screen {
            case "paywall-full": presentPaywall(.browsing)
            case "paywall-skin": presentMiniPaywall(.seasonSkin(.sparkle))
            case "paywall-background": presentMiniPaywall(.backgroundAutoPlant)
            case "paywall-stats": presentMiniPaywall(.stats)
            case "paywall-plant":
                plantLimitCard = PlantLimit(usedToday: 3, dailyLimit: 3, usedThisWeek: 7, weeklyLimit: 10,
                                            nextFreeAt: .now.addingTimeInterval(22_320))
            default: break
            }
        }
    }
}
#endif

/// When the Meadow+ celebrations play. Pure, for the tests.
enum PlusCelebrationTrigger {
    static func shouldPlay(_ variant: PlusCelebration.Variant, ledger: PlusCelebrationLedger,
                           account: String) -> Bool {
        ledger.shouldPlay(variant, appleID: account)
    }

    /// The founding badge is only "seen" when it is really on your name.
    static func foundingIsVisible(_ plus: PlusMembership?, now: Date = .now) -> Bool {
        plus?.badge(at: now) == .founding
    }
}

/// Whether the server turned Meadow+ on during a purchase: it answered while
/// the purchase ran, and its answer is a membership.
enum PlusPurchaseCheck {
    static func serverConfirmed(answersBefore: Int, answersAfter: Int, membership: PlusMembership?,
                                now: Date = .now) -> Bool {
        answersAfter > answersBefore && membership?.isMember(at: now) == true
    }

    /// Subscribe came back without a purchase while this Apple Account
    /// already holds an active Meadow+ that the server does not count for
    /// this Meadow account: it belongs to another one.
    static func alreadySubscribedElsewhere(storeKitActive: Bool, membership: PlusMembership?,
                                           purchasedThisSession: Bool, now: Date = .now) -> Bool {
        storeKitActive && !purchasedThisSession && membership?.isMember(at: now) != true
    }
}

/// Whether the Meadow+ screen says "Renews" or "Ends". Apple's renewal info
/// on this device changes the moment the person cancels; the server hears of
/// it only from Apple's notification, seconds or minutes later. So a "won't
/// renew" from StoreKit wins whenever StoreKit speaks for this account.
enum PlusRenewalRule {
    static func willRenew(server: Bool?, storeKitSpeaks: Bool, storeKitLeads: Bool,
                          storeKitWillRenew: Bool) -> Bool {
        if storeKitLeads { return storeKitWillRenew }
        guard let server else { return storeKitWillRenew }
        if storeKitSpeaks, !storeKitWillRenew { return false }
        return server
    }
}
