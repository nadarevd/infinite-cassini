import SwiftUI

/// Your own rank badge, from the quest board, for every place your name is
/// drawn. Rows loaded before a claim or the hide toggle carry an older tier;
/// `UserBadges` prefers this for your id, so they all agree at once.
struct MyRankBadge: Equatable {
    var userID: UUID
    var tier: RankTier?
    /// Your own Meadow+ badge, nil while you are free or hide your badges.
    /// Your name then carries no badge at all (`NameBadgeRules`).
    var plus: PlusBadgeKind? = nil
    /// False until `my_plus()` has answered (or on a server without it):
    /// your rank then shows as it always has.
    var knowsMembership = false
}

extension EnvironmentValues {
    @Entry var myRankBadge: MyRankBadge?
}

/// A quest rank badge, from the vector assets exported from Figma
/// (`Quest/Rank Badge`). The full drawing is for 96 pt and up, the compact
/// one for names, rows and the tier track (20 to 44 pt), as the component
/// notes say.
struct QuestRankBadge: View {
    var tier: RankTier?
    var size: CGFloat

    var body: some View {
        Image(RankTier.assetName(tier, full: size > 44))
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityLabel(tier.map { "\($0.title) badge" } ?? "No badge yet")
    }
}
