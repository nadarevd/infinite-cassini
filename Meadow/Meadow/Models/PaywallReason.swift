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
    /// Opened the paywall directly, with no blocked action behind it.
    case browsing

    var id: String {
        switch self {
        case .dropLimit:              return "dropLimit"
        case .seedLifetime:           return "seedLifetime"
        case .statsHistory(let range): return "stats-\(range)"
        case .playlistImport:         return "playlistImport"
        case .browsing:               return "browsing"
        }
    }

    /// The full paywall's headline (552:1530). Planting leads: it is what
    /// the free plan limits first, and the comparison below says the rest.
    var headline: String {
        switch self {
        case .seedLifetime: return "Let your seeds last a month."
        case .statsHistory: return "Your whole year, kept."
        case .playlistImport: return "Send your garden to Apple Music."
        case .dropLimit, .browsing: return "Plant as much as you like."
        }
    }
}
