import Foundation

/// A state badge, in priority order: Expiring, then Owned, then Liked.
enum MarkerBadge: Int, CaseIterable, Comparable, Sendable {
    case expiring, owned, liked

    static func < (lhs: MarkerBadge, rhs: MarkerBadge) -> Bool { lhs.rawValue < rhs.rawValue }

    /// The vector asset exported from Figma (`Marker Badge`, 384:20).
    var assetName: String {
        switch self {
        case .expiring: "BadgeExpiring"
        case .owned: "BadgeOwned"
        case .liked: "BadgeLiked"
        }
    }

    var accessibilityText: String {
        switch self {
        case .expiring: "Expiring soon."
        case .owned: "Yours."
        case .liked: "Liked."
        }
    }
}

/// Everything about a seed that changes how its marker reads, apart from the
/// skin. Skin and seed state never mix: state is scale, opacity and badges.
struct MarkerState: Hashable, Sendable {
    var isCollected = false
    var isExpiring = false
    var isOwned = false
    var isLiked = false

    /// At most two, highest priority first: the first goes in slot A, the
    /// second in slot B. A third is dropped (the seed sheet still shows it).
    var badges: [MarkerBadge] {
        let all: [(MarkerBadge, Bool)] = [(.expiring, isExpiring), (.owned, isOwned), (.liked, isLiked)]
        return Array(all.filter(\.1).map(\.0).prefix(MarkerGeometry.badgeSlots.count))
    }

    /// Collected markers fade; their badges do not.
    var bodyOpacity: Double { isCollected ? 0.5 : 1 }
}

extension MarkerState {
    /// The marker state of `seed` for `viewer` at `now`.
    init(seed: Seed, viewer: UUID?, now: Date = .now) {
        let left = seed.expiresAt.timeIntervalSince(now)
        self.init(isCollected: seed.isCollectedByMe,
                  isExpiring: left > 0 && left <= GameRules.expiringSoonWindow,
                  isOwned: viewer != nil && seed.planterID == viewer,
                  isLiked: seed.isLikedByMe)
    }
}
