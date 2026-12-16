import SwiftUI

/// Every badge a name can carry, always in the same order: official, then
/// curator, then member, then the quest rank badge. One view, so the profile header, the seed player and
/// every feed row agree on what a badge looks like and where it goes.
struct UserBadges: View {
    var isOfficial: Bool
    var isCurator: Bool
    /// The server's `badge_kind`: nil for free accounts and hidden badges.
    var plus: PlusBadgeKind?
    var size: CGFloat = 18
    /// For the always-dark player, where the curator disc turns white.
    var onDark: Bool = false
    /// Last slot. The art carries its own rim, so it needs no dark variant.
    var rank: RankTier?
    /// Whose badges these are, so your own come from `myRankBadge`.
    var ownerID: UUID?
    @Environment(\.myRankBadge) private var mine

    init(isOfficial: Bool, isCurator: Bool, plus: PlusBadgeKind? = nil,
         size: CGFloat = 18, onDark: Bool = false, rank: RankTier? = nil) {
        self.isOfficial = isOfficial
        self.isCurator = isCurator
        self.plus = plus
        self.size = size
        self.onDark = onDark
        self.rank = rank
    }

    init(_ actor: ActivityActor, size: CGFloat = 15) {
        self.init(isOfficial: actor.isOfficial, isCurator: actor.isCurator,
                  plus: actor.plusBadge, size: size, rank: actor.badgeTier)
        ownerID = actor.id
    }

    init(_ profile: UserProfile, size: CGFloat = 18, onDark: Bool = false) {
        self.init(isOfficial: profile.isOfficial, isCurator: profile.isCurator,
                  plus: profile.plusBadge, size: size, onDark: onDark, rank: profile.questBadge)
        ownerID = profile.id
    }

    /// For the call sites that build badges from loose fields.
    func owned(by id: UUID?) -> UserBadges {
        var copy = self
        copy.ownerID = id
        return copy
    }

    private var shown: NameBadgeRules.Shown {
        NameBadgeRules.shown(serverPlus: plus, serverRank: rank,
                             isMe: ownerID != nil && mine?.userID == ownerID, mine: mine)
    }

    /// Whether anything would be drawn, so a caller can skip the spacing.
    var isEmpty: Bool { !isOfficial && !isCurator && shown == .init() }

    var body: some View {
        let shown = shown
        HStack(spacing: size * 0.25) {
            if isOfficial { OfficialBadge(size: size) }
            if isCurator {
                CuratorBadge(size: size,
                             fill: onDark ? .white : .primary,
                             glyph: onDark ? .black : Color(.systemBackground))
            }
            if let plus = shown.plus { PlusBadge(kind: plus, size: size) }
            if let rank = shown.rank { QuestRankBadge(tier: rank, size: size) }
        }
        // Never squeezed: a name gives way before its badges do.
        .fixedSize()
    }
}

/// Meadow's official account: the app icon in miniature, a green rounded
/// square with the note-and-leaf mark. The same footprint as `CuratorBadge`
/// so the two sit side by side at one height.
struct OfficialBadge: View {
    var size: CGFloat = 18

    var body: some View {
        Image("MeadowGlyph")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundStyle(.white)
            .padding(size * 0.2)
            .frame(width: size, height: size)
            // The icon's own corner, scaled: about 22% of the side, continuous.
            .background(Meadow.accent, in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .accessibilityElement()
            .accessibilityLabel("Official Meadow account")
    }
}

/// `Name [badges] @handle · date`, the first line of a post the way X sets
/// it. The name gives way first: badges never shrink, the date never
/// shrinks, and the handle only truncates once the name is down to a few
/// letters.
struct UserNameLine: View {
    var actor: ActivityActor
    var date: Date?
    var font: Font = .subheadline
    var badgeSize: CGFloat = 15

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility sizes one line cannot hold name, handle and date:
        // the name was squeezed to a letter. Stack them instead.
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(actor.displayName)
                        .font(font.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    UserBadges(actor, size: badgeSize)
                }
                Text(date.map { "\(actor.handleFormatted) · \($0.relativeShort)" } ?? actor.handleFormatted)
                    .font(font)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            HStack(spacing: 4) {
                Text(actor.displayName)
                    .font(font.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    // The floor is for a long name being squeezed; a name
                    // shorter than it ("Ev") must not be padded out to it.
                    .frame(minWidth: actor.displayName.count > 3 ? 28 : nil, alignment: .leading)
                UserBadges(actor, size: badgeSize)
                Text(actor.handleFormatted)
                    .font(font)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)
                if let date {
                    Text("·").font(font).foregroundStyle(.tertiary)
                    Text(date.relativeShort)
                        .font(font)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
            }
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        UserBadges(isOfficial: true, isCurator: true)
        UserBadges(isOfficial: true, isCurator: true, size: 15)
        UserBadges(isOfficial: true, isCurator: true, size: 15, onDark: true).padding(6).background(.black)
        UserNameLine(actor: ActivityActor(id: UUID(), displayName: "Meadow", handle: "meadow",
                                          isCurator: true, isOfficial: true), date: .now)
        UserNameLine(actor: ActivityActor(id: UUID(), displayName: "A very long display name that goes on",
                                          handle: "someone_with_a_long_handle", isCurator: true), date: .now)
            .frame(width: 300)
    }
    .padding()
}
