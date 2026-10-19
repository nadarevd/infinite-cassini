import Foundation

/// What this build of Meadow is allowed to sell.
///
/// Meadow+ exists before it is sold: every beta account is a founding member
/// on the server (`my_plus()`), so badges, the Meadow+ settings and the
/// founding celebration are live now. What waits for paid launch is the
/// selling: no paywall, no upsell, no product fetch and no purchase path, so
/// a tester never meets a price before the owner names the day.
///
/// ## Why a runtime constant and not `#if`
///
/// A compile-time flag would need a build setting, an `.xcconfig` and a second
/// scheme, all of which can be set wrong without anything failing loudly. This
/// is one Bool that the compiler still type-checks every branch of.
///
/// ## What `paidLaunch == false` does
///
/// - `presentPaywall` and the mini paywalls stop doing anything, except from
///   Settings › Developer › Preview paywalls (`AppModel.previewPaywall`),
///   which only Debug builds contain.
/// - StoreKit is not started at launch: no product fetch and no transaction
///   listener until a preview opens a paywall.
/// - Paid-only surfaces stay out of the UI; see each `sellsSubscription` /
///   `showsPaidFeatures` call site.
/// - Limits are the server's: it applies none until its own paid-launch date.
///
/// ## App Review (Guideline 2.5.19)
///
/// With this false, a Release binary still carries the whole paywall and
/// purchase path, unreachable: a dormant feature. That is acceptable for
/// TestFlight but not for the App Store, so the build submitted to App Review
/// has this true, its subscriptions attached to the submission, and is
/// released by hand on launch day. `scripts/audit-release-binary.sh --store`
/// fails while it is false. Selling is decided here, in the binary Apple
/// reviews, and never by the server: `meadow_paid_launch_date()` only moves
/// free limits and the founding grant, and the review notes say so.
enum BetaMode {

    /// The single switch. Flip it in the build that ships paid launch, after
    /// App Store Connect has the products (see docs/SHIPPING.md, "Selling").
    static let paidLaunch = false

    /// Whether the app may show, sell or mention a subscription.
    static var sellsSubscription: Bool { paidLaunch }

    /// Whether paid-only features appear in the interface at all.
    static var showsPaidFeatures: Bool { paidLaunch }

    /// One line for the places that should say what the build is.
    ///
    /// Never the word "beta": Guideline 2.2 sends betas to TestFlight, and a
    /// reviewer who reads it in the app can reject the build on that alone.
    ///
    /// Held here rather than typed into each screen so the wording cannot
    /// drift, and so there is one thing to delete when the beta ends.
    static let freeNotice = "Every feature in Meadow is free, and there is nothing to subscribe to."
}
