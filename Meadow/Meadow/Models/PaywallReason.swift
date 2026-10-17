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

    /// The full paywall's headline (581:4092), set in the serif with one
    /// italic accent. Planting leads: it is what the free plan limits first,
    /// and the list below says the rest.
    var headline: SerifLine {
        switch self {
        case .seedLifetime: return SerifLine("Let your seeds last a ", accent: "month", tail: ".")
        case .statsHistory: return SerifLine("Your whole year, ", accent: "kept", tail: ".")
        case .playlistImport: return SerifLine("Send your garden to ", accent: "Apple Music", tail: ".")
        case .dropLimit, .browsing: return SerifLine("Plant as much\nas ", accent: "you like", tail: ".")
        }
    }
}

/// A serif headline with one italic accent ("Plant as much as *you like*.").
struct SerifLine: Equatable {
    var lead: String
    var accent: String
    var tail: String

    init(_ lead: String, accent: String, tail: String = "") {
        self.lead = lead
        self.accent = accent
        self.tail = tail
    }
}
