import SwiftUI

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
