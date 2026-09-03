import Foundation

/// Why the paywall is on screen.
///
/// Contextual beats generic: telling someone exactly which limit they just hit
/// converts better *and* is more honest than a wall of features. Every case
/// names the thing the user was actually trying to do.
enum PaywallReason: Identifiable, Hashable {
    /// Ran out of free weekly plantings.
    case dropLimit
    /// Wanted a longer-lived seed.
    case seedLifetime
    /// Asked for Month / 6M / Year stats history.
    case statsHistory(String)
    /// Tried to export collected seeds to Apple Music.
    case playlistImport
    /// Tapped a locked marker skin.
    case cosmetic(String)
    /// Opened the paywall directly, with no blocked action behind it.
    case browsing

    var id: String {
        switch self {
        case .dropLimit:              return "dropLimit"
        case .seedLifetime:           return "seedLifetime"
        case .statsHistory(let range): return "stats-\(range)"
        case .playlistImport:         return "playlistImport"
        case .cosmetic(let name):     return "cosmetic-\(name)"
        case .browsing:               return "browsing"
        }
    }

    /// Names what just happened, in the user's own terms.
    var headline: String {
        switch self {
        case .dropLimit:
            return "You've planted all \(GameRules.freeWeeklyDropLimit) seeds this week"
        case .seedLifetime:
            return "Make your seeds last longer"
        case .statsHistory(let range):
            return "\(range) history is a Meadow+ feature"
        case .playlistImport:
            return "Send your garden to Apple Music"
        case .cosmetic(let name):
            return "\(name) is a Meadow+ marker skin"
        case .browsing:
            return "Meadow+"
        }
    }

    var subheadline: String {
        switch self {
        case .dropLimit:
            return "Your free drops come back Monday. Meadow+ removes the weekly limit entirely."
        case .seedLifetime:
            return "Free seeds live \(Int(GameRules.freeSeedLifetime / 86400)) days. Meadow+ seeds live \(Int(GameRules.premiumSeedLifetime / 86400))."
        case .statsHistory:
            return "Day and Week are free forever. Meadow+ opens up the long view."
        case .playlistImport:
            return "Turn the songs you've collected into a real Apple Music playlist."
        case .cosmetic:
            return "Meadow+ unlocks every marker skin for the seeds you plant."
        case .browsing:
            return "For the planters who keep the city singing."
        }
    }
}
