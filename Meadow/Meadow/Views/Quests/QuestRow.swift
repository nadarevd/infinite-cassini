import SwiftUI

/// The 44 pt ring on a quest row (Figma `Progress ring`): a 3.5 pt arc over a
/// grey track, a tinted disc while in progress, a filled one when ready,
/// a grey check once claimed. A quest shows its 32 pt mission art inside
/// instead (Figma `Quest/Mission Art`, Row): the ring alone carries the state.
struct QuestProgressRing: View {
    var symbolName: String = "hexagon"
    var family: QuestMissionFamily?
    var fraction: Double
    var state: QuestState

    @ScaledMetric(relativeTo: .subheadline) private var size: CGFloat = 44

    var body: some View {
        let line = size * 3.5 / 44
        ZStack {
            Circle().inset(by: line / 2).stroke(state == .claimed ? Color.secondary.opacity(0.5) : Meadow.Quest.track,
                                                lineWidth: line)
            // Nothing at zero: a round cap on an empty arc draws a green dot.
            if state == .ready || (state == .inProgress && fraction > 0) {
                Circle()
                    .inset(by: line / 2)
                    .trim(from: 0, to: state == .ready ? 1 : fraction)
                    .stroke(Meadow.accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if let family {
                Image(family.assetName(detail: false))
                    .resizable()
                    .padding(size * 6 / 44)
            } else {
                Circle()
                    .fill(discFill)
                    .padding(size * 6 / 44)
                Image(systemName: state == .claimed ? "checkmark" : symbolName)
                    .font(.system(size: size * 13 / 44, weight: .medium))
                    .foregroundStyle(glyph)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var discFill: Color {
        switch state {
        case .ready: Meadow.accent
        case .inProgress: Meadow.accent.opacity(0.14)
        case .claimed: .clear
        }
    }

    private var glyph: Color {
        switch state {
        case .ready: Meadow.onBrand
        case .inProgress: Meadow.accent
        case .claimed: .secondary
        }
    }
}

/// One quest: ring, title and progress, then the reward or the Claim button.
/// Equatable on what it draws, not on the claim closure, so a claim
/// re-renders the one row that changed (`.equatable()` at the call site).
struct QuestRow: View, Equatable {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppModel.self) private var model
    var quest: Quest
    var newcomer: Bool
    var grantsRewards: Bool
    var isClaiming: Bool
    var onClaim: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            QuestProgressRing(family: QuestMissionFamily(questID: quest.id), fraction: quest.fraction,
                              state: quest.state)
            // At accessibility sizes the reward goes under the words, so
            // neither the title nor the Claim pill has to break.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) { words; trailing }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                words
                trailing
            }
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityActions {
            if canClaim { Button("Claim \(quest.xp) XP for \(quest.title)", action: onClaim) }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(quest.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(quest.state == .claimed ? .secondary : .primary)
            Text(QuestText.subtitle(quest, newcomer: newcomer, grantsRewards: grantsRewards))
                .font(.footnote)
                .foregroundStyle(quest.state == .ready && grantsRewards ? Meadow.link : .secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    nonisolated static func == (lhs: QuestRow, rhs: QuestRow) -> Bool {
        lhs.quest == rhs.quest && lhs.newcomer == rhs.newcomer
            && lhs.grantsRewards == rhs.grantsRewards && lhs.isClaiming == rhs.isClaiming
    }

    private var canClaim: Bool { grantsRewards && quest.state == .ready }

    @ViewBuilder private var trailing: some View {
        if canClaim {
            MeadowRowAction(title: "Claim", isProminent: true, isEnabled: !isClaiming, action: onClaim)
                .fixedSize()
                .accessibilityLabel("Claim \(quest.xp) XP for \(quest.title)")
        } else if grantsRewards {
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
                QuestReward(primary: QuestText.reward(quest), secondary: quest.skinTier?.rewardLabel,
                            isMuted: quest.state == .claimed)
                if let nameplateName {
                    NameplateRewardChip(name: nameplateName, isMuted: quest.state == .claimed)
                }
            }
        }
    }

    /// The fantasy nameplate this quest grants, by name (CONTRACT.md).
    private var nameplateName: String? {
        NameplateRewards.nameplate(forQuest: quest.id).map { model.nameplates.definition($0)?.name ?? $0.capitalized }
    }

    private var accessibilityText: String {
        let progress = QuestText.spokenSubtitle(quest, newcomer: newcomer, grantsRewards: grantsRewards)
        guard grantsRewards else { return "\(quest.title), \(progress)" }
        let skin = quest.skinTier.map { " and a \($0.rewardLabel.lowercased())" } ?? ""
        let plate = nameplateName.map { " and the \($0) nameplate" } ?? ""
        return "\(quest.title), \(progress), reward \(quest.xp) XP\(skin)\(plate)"
    }
}

/// "+80 XP" over "Rare skin", right-aligned.
struct QuestReward: View {
    var primary: String
    var secondary: String?
    var isMuted = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(primary)
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(isMuted ? .tertiary : .primary)
            if let secondary {
                Text(secondary)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize()
    }
}

/// "Ember nameplate" in a small capsule, under a quest's XP.
struct NameplateRewardChip: View {
    var name: String
    var isMuted = false

    var body: some View {
        Label("\(name) nameplate", systemImage: "sparkles")
            .font(.caption.weight(.semibold))
            .foregroundStyle(isMuted ? Color.secondary : Meadow.accent)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background((isMuted ? Color.secondary : Meadow.accent).opacity(0.12), in: .capsule)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The milestone row for the next badge tier: progress by level, no claim.
struct NextBadgeRow: View {
    var tier: RankTier
    var level: Int

    var body: some View {
        HStack(spacing: 14) {
            QuestProgressRing(symbolName: "hexagon", fraction: Double(level) / Double(tier.minLevel),
                              state: .inProgress)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(tier.title) badge").font(.subheadline.weight(.semibold))
                Text("Level \(level) of \(tier.minLevel)").font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            QuestReward(primary: "Badge", secondary: nil)
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

/// A claimed quest in Completed.
struct CompletedQuestRow: View {
    var quest: CompletedQuest

    var body: some View {
        HStack(spacing: 14) {
            QuestProgressRing(family: QuestMissionFamily(questID: quest.questID), fraction: 1, state: .claimed)
            VStack(alignment: .leading, spacing: 2) {
                Text(quest.title).font(.subheadline.weight(.semibold))
                Text(QuestText.claimedWhen(quest.claimedAt)).font(.footnote)
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            QuestReward(primary: "\(quest.xp) XP", secondary: nil, isMuted: true)
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }
}

/// A social quest (054): its art, title and where it goes, then "+10 XP".
/// Tapping opens the link (the X or Discord app through its universal link
/// when installed, Safari otherwise); once it has opened, the XP lands.
struct SocialQuestRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    var quest: SocialQuest
    var isOpening: Bool

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                QuestProgressRing(family: quest.art, fraction: quest.isDone ? 1 : 0,
                                  state: quest.isDone ? .claimed : .inProgress)
                VStack(alignment: .leading, spacing: 2) {
                    Text(quest.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(quest.isDone ? .secondary : .primary)
                    Text(quest.isDone ? "Done" : quest.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                QuestReward(primary: "+\(quest.xp) XP", secondary: nil, isMuted: quest.isDone)
            }
            .padding(.vertical, 11)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isOpening)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(quest.title), \(quest.isDone ? "done" : quest.detail), reward \(quest.xp) XP")
        .accessibilityHint(quest.isDone ? "" : "Opens the page")
        .accessibilityAddTraits(.isLink)
    }

    private func open() {
        let quest = quest
        openURL(quest.url) { accepted in
            guard accepted, !quest.isDone else { return }
            Task { @MainActor in
                if let message = await model.quests.opened(quest) { model.toasts.error(message) }
            }
        }
    }
}
