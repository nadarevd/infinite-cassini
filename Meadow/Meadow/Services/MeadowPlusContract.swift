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
    /// answers the `my_plus()` row after the update. 403/409 `other_account`.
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

enum PlusSyncError: LocalizedError {
    case otherAccount
    var errorDescription: String? {
        "This Apple Account's Meadow+ belongs to another Meadow account. Sign in to that account to use it."
    }
}
