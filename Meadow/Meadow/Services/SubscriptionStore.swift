import Foundation
import StoreKit
import Observation

/// Meadow+ in StoreKit 2.
///
/// Apple owns the payment sheet, cancellation and refunds; this type reads
/// products, starts purchases and restores, and hands every verified
/// transaction to `onTransaction` so the server can check Apple's signature
/// and record the membership. The server's answer (`my_plus()`) is the
/// entitlement; what StoreKit says here is only the fast local hint that
/// covers the seconds between paying and the server agreeing.
@MainActor
@Observable
final class SubscriptionStore {

    /// Product IDs as the server's contract (042) names them, under the
    /// subscription group "Meadow+". All lowercase, unlike the bundle ID.
    enum Plan: String, CaseIterable, Identifiable {
        case yearly  = "com.dnadarevic.meadow.plus.yearly"   // SubscriptionPlanID.yearly
        case monthly = "com.dnadarevic.meadow.plus.monthly" // SubscriptionPlanID.monthly

        var id: String { rawValue }

        var title: String {
            switch self {
            case .monthly: return "Monthly"
            case .yearly:  return "Yearly"
            }
        }
    }

    private(set) var products: [Product] = []
    /// A verified, unrevoked, unexpired Meadow+ transaction on this Apple
    /// Account. The hint, not the entitlement.
    private(set) var isSubscribed = false
    private(set) var renewalState: Product.SubscriptionInfo.RenewalState?
    private(set) var expirationDate: Date?
    private(set) var activePlan: Plan?
    private(set) var willAutoRenew = true
    private(set) var isInIntroOffer = false
    /// Whether this Apple Account can still take the yearly free week.
    /// Apple allows one introductory offer per subscription group. False
    /// until StoreKit has said so: never promise a trial that isn't there.
    private(set) var isTrialEligible = false
    private(set) var isLoading = false
    /// User-facing explanation when plans can't be shown. Deliberately not the
    /// developer's diagnosis: an end user must never be told to open Xcode.
    private(set) var unavailableReason: String?

    private static var noProductsMessage: String {
        #if DEBUG
        "No products returned. Run from Xcode with the StoreKit configuration selected (Scheme → Run → Options), or publish them in App Store Connect."
        #else
        "Plans couldn't be loaded right now. Check your connection and try again."
        #endif
    }

    /// Runs for the lifetime of the app once started; AppModel owns one store
    /// from launch to termination, so there is nothing to cancel.
    private var updatesTask: Task<Void, Never>?
    /// Whether `start()` has run, so a surface can offer Restore only once
    /// StoreKit is listening.
    var isStarted: Bool { updatesTask != nil }
    /// Every verified transaction, as its JWS, for the server. Purchases,
    /// renewals, Ask to Buy approvals, refunds and restores all arrive here.
    var onTransaction: ((String) async -> Void)?
    /// Called when the local hint changes, so the app can re-ask the server.
    var onEntitlementChange: ((Bool) -> Void)?
    /// A new Meadow+ subscription that arrived outside `purchase`: an Ask to
    /// Buy approval, or a purchase on another device.
    var onNewSubscription: (() -> Void)?
    /// Called after a renewal status change that came with no transaction
    /// (auto-renew turned off or back on in Manage Subscription), so the app
    /// can re-ask the server, whose Apple notification may lag.
    var onRenewalChange: (() -> Void)?
    private var statusTask: Task<Void, Never>?

    /// Starts listening to the App Store. Not from `init`: a build that sells
    /// nothing must not hold a transaction observer open on every launch.
    func start() {
        guard updatesTask == nil else { return }
        // Transactions arrive at any time (renewals, Ask to Buy approvals,
        // refunds, purchases on another device), not only during a purchase.
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                await self.handle(update)
            }
        }
        // Turning auto-renew off makes no transaction, only a status update.
        statusTask = Task { [weak self] in
            for await _ in Product.SubscriptionInfo.Status.updates {
                guard let self else { return }
                let before = self.willAutoRenew
                await self.refreshEntitlement()
                if self.willAutoRenew != before { self.onRenewalChange?() }
            }
        }
        // Anything left unfinished last time (a crash between paying and
        // finishing, or a finish StoreKit never recorded) is sent and
        // finished now; `Transaction.updates` does not replay it.
        Task { [weak self] in
            for await unfinished in Transaction.unfinished {
                guard let self else { return }
                await self.handle(unfinished)
            }
        }
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        // An unverified transaction is never finished and never sent: it
        // stays in the queue, and the server would refuse its signature anyway.
        guard case .verified(let transaction) = result else { return }
        let isPlus = Plan(rawValue: transaction.productID) != nil
        if isPlus {
            await onTransaction?(result.jwsRepresentation)
        }
        await transaction.finish()
        let renewedBefore = willAutoRenew
        await refreshEntitlement()
        if willAutoRenew != renewedBefore { onRenewalChange?() }
        if isPlus, transaction.reason == .purchase, !transaction.isUpgraded,
           PlusTransactionRule.isActive(revoked: transaction.revocationDate != nil,
                                        expires: transaction.expirationDate) {
            onNewSubscription?()
        }
    }

    // MARK: - Loading

    func load() async {
        start()
        isLoading = true
        defer { isLoading = false }

        do {
            let fetched = try await Self.fetchProducts(timeout: .seconds(15))
            products = Plan.allCases.compactMap { plan in fetched.first { $0.id == plan.rawValue } }
            unavailableReason = fetched.isEmpty ? Self.noProductsMessage : nil
        } catch {
            products = []
            #if DEBUG
            unavailableReason = error.localizedDescription
            #else
            unavailableReason = "Plans couldn't be loaded right now. Check your connection and try again."
            #endif
        }
        await refreshEntitlement()
    }

    /// The products, or a failure after `timeout`: a paywall shows Try again
    /// rather than a spinner that never ends.
    private nonisolated static func fetchProducts(timeout: Duration) async throws -> [Product] {
        try await withThrowingTaskGroup(of: [Product].self) { group in
            group.addTask { try await Product.products(for: Plan.allCases.map(\.rawValue)) }
            group.addTask {
                try await Task.sleep(for: timeout)
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next() ?? []
        }
    }

    /// Asks StoreKit again whether the yearly free week is still on offer:
    /// after any transaction, not only at load, so a used trial is never
    /// offered twice.
    private func refreshTrialEligibility() async {
        guard let yearly = product(for: .yearly)?.subscription else {
            isTrialEligible = false
            return
        }
        isTrialEligible = await yearly.isEligibleForIntroOffer
    }

    func product(for plan: Plan) -> Product? {
        products.first { $0.id == plan.rawValue }
    }

    /// What the paywalls draw for a plan: StoreKit's live price and terms,
    /// as a value, so the views stay thin and can be staged in tests.
    func offer(for plan: Plan) -> PlusPlanOffer? {
        #if DEBUG
        if let stagedOffers { return stagedOffers.first { $0.plan == plan } }
        #endif
        guard var offer = product(for: plan).map({ PlusPlanOffer(plan: plan, product: $0, trialEligible: isTrialEligible) })
        else { return nil }
        if plan == .yearly, let yearly = product(for: .yearly), let monthly = product(for: .monthly) {
            offer.savings = PlusPlanOffer.savings(yearly: yearly.price, monthly: monthly.price)
        }
        return offer
    }

    var hasOffers: Bool { offer(for: .yearly) != nil || offer(for: .monthly) != nil }

    #if DEBUG
    /// Screenshot tests only: offers for a machine whose StoreKit test
    /// session cannot serve `Meadow.storekit`.
    var stagedOffers: [PlusPlanOffer]?
    #endif

    // MARK: - Entitlement

    func refreshEntitlement() async {
        var best: Transaction?

        // The active entitlement with the latest expiry. An upgraded-from
        // plan and a refunded one never count.
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Plan(rawValue: transaction.productID) != nil,
                  !transaction.isUpgraded,
                  PlusTransactionRule.isActive(revoked: transaction.revocationDate != nil,
                                               expires: transaction.expirationDate) else { continue }
            if let current = best,
               (current.expirationDate ?? .distantFuture) >= (transaction.expirationDate ?? .distantFuture) {
                continue
            }
            best = transaction
        }

        var entitled = best != nil
        let plan = best.flatMap { Plan(rawValue: $0.productID) }
        let expiry = best?.expirationDate
        let intro = best?.offer?.type == .introductory

        // Renewal state says why a lapsed subscription lapsed, which is what
        // the settings screen needs to show something useful. Taken from the
        // status of the plan in force, never another plan in the group.
        var state: Product.SubscriptionInfo.RenewalState?
        var autoRenew = true
        if let best, let groupID = best.subscriptionGroupID ?? products.first?.subscription?.subscriptionGroupID,
           let statuses = try? await Product.SubscriptionInfo.status(for: groupID),
           let current = statuses.first(where: { status in
               if case .verified(let info) = status.transaction { return info.productID == best.productID }
               return false
           }) {
            state = current.state
            if case .verified(let info) = current.renewalInfo {
                autoRenew = info.willAutoRenew
            }
            // The status can learn of an expiry or refund before the
            // entitlement list drops the transaction: it ends the hint too.
            if current.state == .expired || current.state == .revoked { entitled = false }
        }
        // A period that ends with auto-renew on should be followed by its
        // renewal, but StoreKit can record that renewal without announcing
        // it on `Transaction.updates` (or sync it late). Keep re-reading the
        // entitlements for a while so the hint comes back without a relaunch.
        let lapsedWhileRenewing = !entitled && isSubscribed && willAutoRenew
        if entitled {
            renewalRechecksLeft = 0
            scheduleExpiryCheck(expiry)
        } else if lapsedWhileRenewing || renewalRechecksLeft > 0 {
            if lapsedWhileRenewing { renewalRechecksLeft = Self.renewalRechecks }
            renewalRechecksLeft -= 1
            scheduleExpiryCheck(.now.addingTimeInterval(Self.renewalRecheckInterval - 1))
        } else {
            scheduleExpiryCheck(nil)
        }
        renewalState = state
        willAutoRenew = autoRenew

        await refreshTrialEligibility()

        activePlan = plan
        expirationDate = expiry
        isInIntroOffer = intro
        let changed = entitled != isSubscribed
        isSubscribed = entitled
        if changed { onEntitlementChange?(entitled) }
    }

    /// Re-checks the entitlement the moment the current period ends, so an
    /// expiry that arrives with no transaction (a lapse without renewal)
    /// still ends Meadow+ on this device without a relaunch.
    private var expiryTask: Task<Void, Never>?
    /// After a lapse with auto-renew on: how many more re-reads are left
    /// while waiting for StoreKit to show the renewal.
    private var renewalRechecksLeft = 0
    private static let renewalRechecks = 20
    private static let renewalRecheckInterval: TimeInterval = 30

    private func scheduleExpiryCheck(_ expiry: Date?) {
        expiryTask?.cancel()
        guard let expiry else { expiryTask = nil; return }
        expiryTask = Task { [weak self] in
            let wait = max(1, expiry.timeIntervalSinceNow + 1)
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            await self?.refreshEntitlement()
        }
    }

    // MARK: - Purchasing

    enum PurchaseOutcome: Equatable {
        /// Paid, or the free week started. `startedTrial` picks the words.
        case subscribed(startedTrial: Bool)
        /// Ask to Buy, or a payment method that needs attention. The
        /// transaction arrives later through `Transaction.updates`.
        case pending
        case cancelled
    }

    /// `account` becomes the transaction's `appAccountToken`, so the server
    /// can tie an App Store notification (a renewal, a refund) to the Meadow
    /// account that paid, even one that arrives with no app open.
    func purchase(_ plan: Plan, account: UUID?) async throws -> PurchaseOutcome {
        guard let product = product(for: plan) else {
            throw SubscriptionError.unavailable(unavailableReason ?? "That plan isn't available.")
        }
        var options: Set<Product.PurchaseOption> = []
        if let account { options.insert(.appAccountToken(account)) }

        let result = try await product.purchase(options: options)
        switch result {
        case .success(let verification):
            guard case .verified(let transaction) = verification else {
                throw SubscriptionError.unverified
            }
            await onTransaction?(verification.jwsRepresentation)
            await transaction.finish()
            await finishIfStillUnfinished(transaction.id)
            await refreshEntitlement()
            return .subscribed(startedTrial: transaction.offer?.type == .introductory)
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }

    /// StoreKit can drop the finish of a transaction it has only just handed
    /// over (seen in the StoreKit test environment): finish it again from
    /// the unfinished queue, so it is never redelivered as new.
    private func finishIfStillUnfinished(_ id: UInt64) async {
        for await result in Transaction.unfinished {
            guard case .verified(let transaction) = result, transaction.id == id else { continue }
            await transaction.finish()
        }
    }

    /// Asks the App Store for this Apple Account's purchases, then sends each
    /// current one to the server, which is what actually restores Meadow+ on
    /// a new device or account.
    func restore() async throws {
        try await AppStore.sync()
        await sendCurrentEntitlements()
        await refreshEntitlement()
    }

    /// Hands every current Meadow+ transaction to `onTransaction`, without
    /// asking the App Store first: what the device already holds.
    func sendCurrentEntitlements() async {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Plan(rawValue: transaction.productID) != nil else { continue }
            await onTransaction?(result.jwsRepresentation)
        }
    }
}

/// When a StoreKit transaction still counts. Pure, for the tests: a refund
/// (revocation) ends it at once, and so does its expiry.
enum PlusTransactionRule {
    static func isActive(revoked: Bool, expires: Date?, now: Date = .now) -> Bool {
        guard !revoked else { return false }
        return expires.map { $0 > now } ?? true
    }
}

enum SubscriptionError: LocalizedError {
    case unavailable(String)
    case unverified

    var errorDescription: String? {
        switch self {
        case .unavailable(let detail): return detail
        case .unverified:             return "That purchase couldn't be verified with the App Store."
        }
    }
}

extension Product.SubscriptionInfo.RenewalState {
    var label: String {
        switch self {
        case .subscribed:           return "Active"
        case .inGracePeriod:        return "Active, billing issue"
        case .inBillingRetryPeriod: return "Payment failed"
        case .expired:              return "Expired"
        case .revoked:              return "Refunded"
        default:                    return "Unknown"
        }
    }
}

/// The offer's words, from StoreKit's live values (never typed prices), in
/// the Figma's phrasing. Pure so the App Review wording is pinned by tests.
struct PlusOfferCopy: Equatable {
    enum Period: Equatable { case month, year }

    var price: String
    var period: Period
    /// Days of free trial, when the account can still take it.
    var trialDays: Int?

    var perPeriod: String { period == .year ? "a year" : "a month" }

    /// The call to action. Never "free" unless a free trial is really on offer.
    var button: String {
        guard let trialDays else { return "Subscribe for \(price) \(perPeriod)" }
        return "Start \(trialAdjective(trialDays)) free trial"
    }

    /// The subscription's title, as App Store Connect names it.
    var title: String { period == .year ? "Meadow+ Yearly" : "Meadow+ Monthly" }

    private var every: String { period == .year ? "every year" : "every month" }

    /// The terms by the button on every surface that sells (Guideline 3.1.2,
    /// Schedule 2): title, period, the price billed, when a trial turns into
    /// a charge, auto-renewal and how to cancel.
    var disclosure: String {
        let renews = "Renews automatically \(every) until you cancel. "
            + "Cancel at least 24 hours before it renews in Settings › Apple Account › Subscriptions."
        guard let trialDays else { return "\(title). \(price) \(perPeriod), charged when you subscribe. \(renews)" }
        return "\(title). \(price) \(perPeriod) after a \(trialAdjective(trialDays)) free trial, "
            + "charged when the trial ends. \(renews)"
    }

    /// The price billed, in words: the largest price line on every paywall
    /// (above the button), larger than any per-month figure or saving.
    var barLine: String {
        guard let trialDays else { return "\(price) \(perPeriod)" }
        // The billed price leads; the trial follows (Guideline 3.1.2).
        return "\(price) \(perPeriod) after a \(trialAdjective(trialDays)) free trial"
    }

    /// The trial tag on the yearly card.
    var trialTag: String? { trialDays.map { "\(trialLength($0)) free" } }

    private func trialLength(_ days: Int) -> String {
        days % 7 == 0 ? weeks(days) : "\(days) days"
    }

    /// "1-week", "2-week", "3-day": the trial's length before "free trial".
    private func trialAdjective(_ days: Int) -> String {
        days % 7 == 0 ? "\(days / 7)-week" : "\(days)-day"
    }

    private func weeks(_ days: Int) -> String {
        days == 7 ? "1 week" : "\(days / 7) weeks"
    }
}

extension Product {
    /// `PlusOfferCopy` for this product; the trial only when `eligible`.
    func offerCopy(trialEligible: Bool) -> PlusOfferCopy {
        let period: PlusOfferCopy.Period = subscription?.subscriptionPeriod.unit == .year ? .year : .month
        var days: Int?
        if trialEligible, let offer = subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
            let p = offer.period
            switch p.unit {
            case .day: days = p.value
            case .week: days = p.value * 7
            case .month: days = p.value * 30
            default: days = nil
            }
        }
        return PlusOfferCopy(price: displayPrice, period: period, trialDays: days)
    }

    /// "$3.00/mo" for the yearly card, from the live price. Secondary only:
    /// the card draws it smaller than the price billed.
    var monthlyEquivalent: String? {
        guard subscription?.subscriptionPeriod.unit == .year else { return nil }
        return (price / 12).formatted(priceFormatStyle) + "/mo"
    }
}

/// One plan as the paywalls show it.
struct PlusPlanOffer: Equatable {
    var plan: SubscriptionStore.Plan
    var displayPrice: String
    /// "$3.00/mo", for the yearly card.
    var monthlyEquivalent: String?
    var copy: PlusOfferCopy
    /// "Save 40%", for the yearly card: against twelve months of monthly.
    var savings: String? = nil

    /// "Save 40%" from the live prices ($35.99 against 12 × $4.99), rounded
    /// to the nearest percent; nil when the year saves nothing.
    static func savings(yearly: Decimal, monthly: Decimal) -> String? {
        let twelve = monthly * 12
        guard twelve > 0, yearly < twelve else { return nil }
        let fraction = NSDecimalNumber(decimal: (twelve - yearly) / twelve).doubleValue
        let percent = Int((fraction * 100).rounded())
        return percent > 0 ? "Save \(percent)%" : nil
    }
}

extension PlusPlanOffer {
    init(plan: SubscriptionStore.Plan, product: Product, trialEligible: Bool) {
        self.init(plan: plan, displayPrice: product.displayPrice,
                  monthlyEquivalent: product.monthlyEquivalent,
                  copy: product.offerCopy(trialEligible: trialEligible))
    }
}
