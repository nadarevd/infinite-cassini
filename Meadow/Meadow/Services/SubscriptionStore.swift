import Foundation
import StoreKit
import Observation

/// Meadow+ subscription, via StoreKit 2.
///
/// Apple takes the revenue share and owns the payment sheet, cancellation and
/// refunds — by policy we cannot cancel or change a plan behind their back, so
/// this type reads status and starts purchases, and hands everything else to
/// the system sheet.
@MainActor
@Observable
final class SubscriptionStore {

    enum Plan: String, CaseIterable, Identifiable {
        case monthly = "com.dnadarevic.Meadow.plus.monthly"
        case yearly  = "com.dnadarevic.Meadow.plus.yearly"

        var id: String { rawValue }

        var title: String {
            switch self {
            case .monthly: return "Monthly"
            case .yearly:  return "Yearly"
            }
        }
    }

    private(set) var products: [Product] = []
    private(set) var isSubscribed = false
    private(set) var renewalState: Product.SubscriptionInfo.RenewalState?
    private(set) var expirationDate: Date?
    private(set) var activePlan: Plan?
    private(set) var willAutoRenew = true
    private(set) var isLoading = false
    /// User-facing explanation when plans can't be shown. Deliberately not the
    /// developer's diagnosis — an end user must never be told to open Xcode.
    private(set) var unavailableReason: String?

    private static var noProductsMessage: String {
        #if DEBUG
        "No products returned. Run from Xcode with the StoreKit configuration selected (Scheme → Run → Options), or publish them in App Store Connect."
        #else
        "Plans couldn't be loaded right now. Check your connection and try again."
        #endif
    }

    /// Taken from whichever product loaded: a local StoreKit configuration file
    /// uses a UUID here while App Store Connect uses a numeric id, so this is
    /// never safe to hardcode.
    private(set) var groupID: String?

    /// Runs for the lifetime of the app. Not cancellable from `deinit` — that's
    /// nonisolated and can't touch main-actor state — and there's nothing to
    /// cancel anyway: AppModel owns one store from launch to termination.
    private var updatesTask: Task<Void, Never>?
    /// Called whenever entitlement changes so AppModel can mirror it.
    var onEntitlementChange: ((Bool) -> Void)?

    init() {
        // No subscription in this build, so nothing observes the App Store.
        // AppModel already skips `load()`, but the listener starts from the
        // initialiser, and AppModel holds this store as a stored property —
        // so without this guard a build that sells nothing would still open a
        // StoreKit transaction observer on every launch.
        guard BetaMode.plusEnabled else { return }

        // Transactions can arrive at any time (renewals, Ask to Buy approvals,
        // purchases made on another device), so this listener runs for the
        // lifetime of the app rather than only during a purchase.
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                }
                await self.refreshEntitlement()
            }
        }
    }

    // MARK: - Loading

    func load() async {
        // Belt and braces: `load()` is reachable from anywhere that holds the
        // store, and fetching products is the call that actually contacts the
        // App Store.
        guard BetaMode.plusEnabled else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let fetched = try await Product.products(for: Plan.allCases.map(\.rawValue))
            // Yearly first: it's the better value, so it leads.
            products = fetched.sorted { ($0.price / priceDivisor($0)) < ($1.price / priceDivisor($1)) }
            groupID = products.first?.subscription?.subscriptionGroupID
            unavailableReason = fetched.isEmpty ? Self.noProductsMessage : nil
        } catch {
            products = []
            unavailableReason = error.localizedDescription
        }
        await refreshEntitlement()
    }

    /// Normalises price to a per-month figure for sorting and savings copy.
    private func priceDivisor(_ product: Product) -> Decimal {
        guard let period = product.subscription?.subscriptionPeriod else { return 1 }
        switch period.unit {
        case .year:  return Decimal(12 * period.value)
        case .month: return Decimal(period.value)
        case .week:  return Decimal(period.value) / 4
        default:     return 1
        }
    }

    func product(for plan: Plan) -> Product? {
        products.first { $0.id == plan.rawValue }
    }

    // MARK: - Entitlement

    func refreshEntitlement() async {
        var entitled = false
        var plan: Plan?

        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard transaction.revocationDate == nil else { continue }
            if let expiry = transaction.expirationDate, expiry < .now { continue }
            if let matched = Plan(rawValue: transaction.productID) {
                entitled = true
                plan = matched
                expirationDate = transaction.expirationDate
            }
        }

        // Renewal state tells us *why* a lapsed subscription lapsed, which is
        // what the settings screen needs to show something useful.
        if let groupID,
           let statuses = try? await Product.SubscriptionInfo.status(for: groupID),
           let current = statuses.first {
            renewalState = current.state
            if case .verified(let info) = current.renewalInfo {
                willAutoRenew = info.willAutoRenew
            }
        }

        activePlan = plan
        if entitled != isSubscribed {
            isSubscribed = entitled
            onEntitlementChange?(entitled)
        } else {
            isSubscribed = entitled
        }
    }

    // MARK: - Purchasing

    enum PurchaseOutcome {
        case subscribed
        case pending
        case cancelled
    }

    func purchase(_ plan: Plan) async throws -> PurchaseOutcome {
        guard let product = product(for: plan) else {
            throw SubscriptionError.unavailable(unavailableReason ?? "That plan isn't available.")
        }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            guard case .verified(let transaction) = verification else {
                throw SubscriptionError.unverified
            }
            await transaction.finish()
            await refreshEntitlement()
            return .subscribed

        case .pending:
            // Ask to Buy, or a payment method needing action.
            return .pending

        case .userCancelled:
            return .cancelled

        @unknown default:
            return .cancelled
        }
    }

    func restore() async throws {
        try await AppStore.sync()
        await refreshEntitlement()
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
        case .inGracePeriod:        return "Active — billing issue"
        case .inBillingRetryPeriod: return "Payment failed"
        case .expired:              return "Expired"
        case .revoked:              return "Refunded"
        default:                    return "Unknown"
        }
    }
}

extension Product {
    /// "$3.99 / month"
    var pricePerPeriodLabel: String {
        guard let period = subscription?.subscriptionPeriod else { return displayPrice }
        let unit: String
        switch period.unit {
        case .day:   unit = period.value == 1 ? "day" : "\(period.value) days"
        case .week:  unit = period.value == 1 ? "week" : "\(period.value) weeks"
        case .month: unit = period.value == 1 ? "month" : "\(period.value) months"
        case .year:  unit = period.value == 1 ? "year" : "\(period.value) years"
        @unknown default: unit = "period"
        }
        return "\(displayPrice) / \(unit)"
    }

    /// Introductory offer described plainly, e.g. "Free for 1 week".
    var introOfferLabel: String? {
        guard let offer = subscription?.introductoryOffer else { return nil }
        let period = offer.period
        let unit: String
        switch period.unit {
        case .day:   unit = period.value == 1 ? "day" : "\(period.value) days"
        case .week:  unit = period.value == 1 ? "week" : "\(period.value) weeks"
        case .month: unit = period.value == 1 ? "month" : "\(period.value) months"
        case .year:  unit = period.value == 1 ? "year" : "\(period.value) years"
        @unknown default: return nil
        }
        switch offer.paymentMode {
        case .freeTrial:   return "Free for \(unit)"
        case .payAsYouGo:  return "\(offer.displayPrice) / \(unit) to start"
        case .payUpFront:  return "\(offer.displayPrice) for the first \(unit)"
        default:           return nil
        }
    }
}
