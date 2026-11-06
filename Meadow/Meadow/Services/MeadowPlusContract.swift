import Foundation

/// Every name the app shares with the Meadow+ server work, in one place, so
/// the server's contract is checked against one file rather than a search.
enum MeadowPlusContract {
    /// `my_plus()`: plus_status, plus_expires_at, founding_number,
    /// founding_since, show_badges, in_trial, will_renew, product_id.
    static let myPlus = "my_plus"
    /// `set_show_badges(show boolean)`.
    static let setShowBadges = "set_show_badges"
    /// meadow-auth: POST `{ "signed_transaction": <JWS> }`, session bearer;
    /// answers the `my_plus()` row after the update. A refusal is 403/409
    /// with `{ "reason": ... }`: `other_account` or `sandbox_not_allowed`.
    static let syncPath = "plus/sync"
    /// Weekly and daily planting refusals; the error's `hint` is when the
    /// next seed is free, and `planting_allowance.next_free_at` says it too.
    static let weeklyLimitCode = "MW004"
    static let dailyLimitCode = "MW005"
    /// Auto-plants go through their own RPC, so the server counts them
    /// against the free 3 a week and the 20 a day.
    static let autoPlant = "auto_plant_seed"
    /// The founding-member terms ("Read the promise").
    static let promiseURL = URL(string: "\(APIConfig.webURL)/terms#meadow-plus")!
    static let termsURL = URL(string: "\(APIConfig.webURL)/terms")!
    /// The paywalls' "Terms of Use (EULA)": Apple's standard licensed
    /// application EULA, which covers subscriptions. Meadow's own /terms still
    /// says Meadow+ is not on sale, so it cannot be the purchase terms yet.
    static let eulaURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyURL = URL(string: "\(APIConfig.webURL)/privacy")!
}

enum PlusSyncError: LocalizedError, Equatable {
    case otherAccount
    /// The server refused a sandbox (test) transaction for this account
    /// (`sandbox_not_allowed`). Not another account's subscription, so it is
    /// never remembered as one (`PlusRefusalMemory`).
    case sandboxNotAllowed
    /// StoreKit took the payment but the server did not turn Meadow+ on
    /// (an error, a refusal or no answer). Never celebrated (2.1).
    case notConfirmed

    /// The refusal a `plus/sync` answer names, if it names one. Only a
    /// 403/409 whose body gives a known `reason`; anything else is left to
    /// the generic HTTP failure.
    static func refusal(status: Int, body: Data) -> PlusSyncError? {
        guard status == 403 || status == 409,
              let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else { return nil }
        switch json["reason"] as? String {
        case "other_account": return .otherAccount
        case "sandbox_not_allowed": return .sandboxNotAllowed
        default: return nil
        }
    }

    var errorDescription: String? {
        switch self {
        case .otherAccount:
            return "This Apple Account's Meadow+ belongs to another Meadow account. Sign in to that account to use it."
        case .sandboxNotAllowed:
            return "Meadow couldn't confirm this test purchase. Please contact support@plantasong.com."
        case .notConfirmed:
            return "Your purchase went through, but Meadow couldn't turn on Meadow+ yet. "
                + "Try Restore Purchases, or contact support@plantasong.com."
        }
    }
}
