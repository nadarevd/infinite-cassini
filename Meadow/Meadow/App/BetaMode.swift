import Foundation

/// What this build of Meadow is allowed to offer.
///
/// Meadow goes to the public as a **free beta**, and the beta contains no
/// Meadow+ at all: not the purchase, not the paywall, not the upsell copy, and
/// not the five paid features themselves. The person shipping it is an
/// individual who has not registered a business, so the app must not present a
/// subscription of any kind — and an app that shows a locked door it will not
/// sell you a key for is worse than one that shows no door.
///
/// ## Why a runtime constant and not `#if`
///
/// A compile-time flag would need a build setting, an `.xcconfig` and a second
/// scheme, all of which can be set wrong without anything failing loudly. This
/// is one Bool that the compiler still type-checks every branch of, so the
/// Meadow+ code cannot rot while it is switched off. Flipping `plusEnabled`
/// back to `true` restores the paid tier exactly as it was.
///
/// ## What `plusEnabled == false` does
///
/// - `AppModel.isPremium` is always `false`. Everyone is on the free tier, so
///   the free limits are the limits, and the beta actually tests them.
/// - `presentPaywall` and `requirePremium` stop doing anything. Nothing can put
///   the paywall on screen even if a call site is missed.
/// - StoreKit is never touched: no product fetch, no entitlement listener, no
///   purchase path. Instruments will show no connection to the App Store.
/// - Paid-only surfaces are removed from the UI rather than disabled. See the
///   call sites, each of which reads `BetaMode.plusEnabled` directly.
///
/// `PaywallView`, `SubscriptionSettingsView`, `MeadowUpsell` and
/// `SubscriptionStore` are all still in the target and still compile. Nothing
/// reaches them. They are kept whole because the tier is coming back.
enum BetaMode {

    /// The single switch. `false` ships the free beta; `true` restores Meadow+.
    ///
    /// Everything about the paid tier keys off this one constant, so turning
    /// the tier back on is this line and a pass over `Meadow.storekit`.
    static let plusEnabled = false

    /// Whether the app may show, sell or mention a subscription.
    ///
    /// Reads better than the raw flag at a call site that is about money, and
    /// gives the two concerns separate names if they ever need to separate —
    /// for example a build that grants the features to everyone without
    /// selling anything.
    static var sellsSubscription: Bool { plusEnabled }

    /// Whether paid-only features appear in the interface at all.
    static var showsPaidFeatures: Bool { plusEnabled }

    /// One line for the places that should say what the build is.
    ///
    /// Never the word "beta": Guideline 2.2 sends betas to TestFlight, and a
    /// reviewer who reads it in the app can reject the build on that alone.
    ///
    /// Held here rather than typed into each screen so the wording cannot
    /// drift, and so there is one thing to delete when the beta ends.
    static let freeNotice = "Every feature in Meadow is free, and there is nothing to subscribe to."
}
