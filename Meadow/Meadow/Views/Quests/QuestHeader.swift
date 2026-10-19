import SwiftUI

/// The top of the Quests sheet: the badge in its tier ring, the level, the
/// XP bar, and (once you have done something) the three stats.
struct QuestHeader: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var progress: QuestProgress
    /// "Last synced 9:12" replaces the XP-to-go line while offline.
    var syncedAt: Date?

    var body: some View {
        let level = progress.level
        VStack(alignment: .leading, spacing: 18) {
            // At accessibility sizes the tier line moves under the ring, so the
            // level column stays two short lines and the header one screen high.
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 20) {
                    BadgeRing(tier: progress.badge, fraction: QuestLevels.tierFraction(forXP: progress.xp))
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Level")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("\(level.level)")
                            .scaledFont(60, weight: .heavy, design: .rounded, relativeTo: .largeTitle)
                            .tracking(-1.8)
                            .contentTransition(.numericText(value: Double(level.level)))
                        if !typeSize.isAccessibilitySize { tierLine(level: level.level) }
                    }
                }
                if typeSize.isAccessibilitySize { tierLine(level: level.level) }
            }
            VStack(alignment: .leading, spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) { xpLines(level) }
                    VStack(alignment: .leading, spacing: 2) { xpLines(level) }
                }
                XPBar(fraction: level.fraction, height: 16)
            }
        }
        // The header is a summary, not the content: capped, as the player is,
        // so the first quest is on the first screen at the largest sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// One Text, so at large sizes it wraps between words, never inside one.
    private func tierLine(level: Int) -> some View {
        let next = RankTier.next(after: level).map { Text(" · \($0.title) at \($0.minLevel)").foregroundStyle(.secondary) }
        let badge = Text(progress.badge?.title ?? "No\u{00A0}badge\u{00A0}yet").fontWeight(.semibold)
        return Text("\(badge)\(next ?? Text(""))")
            .font(.subheadline)
    }

    @ViewBuilder private func xpLines(_ level: LevelProgress) -> some View {
        Text(QuestText.xp(progress))
            .font(.system(.headline, design: .rounded).weight(.bold))
            .contentTransition(.numericText(value: Double(progress.xp)))
        Spacer(minLength: 8)
        Text(trailingText(level))
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private func trailingText(_ level: LevelProgress) -> String {
        if let syncedAt { return "Last synced \(syncedAt.formatted(date: .omitted, time: .shortened))" }
        return level.isMax ? "Top level" : "\(level.xpToNext) XP to Level \(level.level + 1)"
    }

    private var accessibilityText: String {
        let level = progress.level
        let badge = progress.badge.map { "\($0.title) badge" } ?? "no badge yet"
        guard !level.isMax else { return "Level \(level.level), \(badge), \(progress.xp) XP" }
        return "Level \(level.level), \(badge), \(level.xpIntoLevel) of \(level.xpForLevel) XP, "
            + "\(level.xpToNext) to Level \(level.level + 1)"
    }
}

/// The rank badge inside a ring showing progress to the next badge tier.
struct BadgeRing: View {
    var tier: RankTier?
    var fraction: Double
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 116

    var body: some View {
        let side = min(size, 140)
        let line = side * 7 / 116
        ZStack {
            Circle().inset(by: line / 2).stroke(Meadow.Quest.track, lineWidth: line)
            if fraction > 0 {
                Circle()
                    .inset(by: line / 2)
                    .trim(from: 0, to: fraction)
                    .stroke(Meadow.accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            QuestRankBadge(tier: tier, size: side * 76 / 116)
        }
        .frame(width: side, height: side)
    }
}

/// The XP bar: green fill with a specular line and, while the sheet is
/// open, the shimmer. The fill springs when XP lands; Reduce Motion
/// cross-fades it instead.
struct XPBar: View {
    var fraction: Double
    var height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width * min(1, max(0, fraction))
            ZStack(alignment: .leading) {
                Capsule().fill(Meadow.Quest.track)
                if fraction > 0 {
                    ZStack(alignment: .topLeading) {
                        Capsule().fill(Meadow.accent)
                        if height >= 12 {
                            Capsule()
                                .fill(.white.opacity(0.38))
                                .frame(width: max(0, width - 16), height: 4)
                                .offset(x: 8, y: 3)
                        }
                        if !reduceMotion { XPShimmer(height: height) }
                    }
                    .frame(width: max(height, width))
                    .clipShape(Capsule())
                }
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.8),
                   value: fraction)
        .accessibilityHidden(true)
    }
}

/// The soft band that sweeps the fill: 1.4 s ease-in-out every 4 s, three
/// sweeps per open, then rest. A leaf of its own, so only it redraws, and
/// only as an offset.
private struct XPShimmer: View {
    var height: CGFloat
    @State private var swept = false

    var body: some View {
        GeometryReader { proxy in
            let band = height >= 12 ? 42.0 : 28.0
            LinearGradient(colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: band)
                .offset(x: swept ? proxy.size.width : -band)
        }
        .task {
            for _ in 0..<3 {
                try? await Task.sleep(for: .seconds(1))
                withAnimation(.easeInOut(duration: 1.4)) { swept = true }
                try? await Task.sleep(for: .seconds(3))
                swept = false
            }
        }
    }
}

/// Quests done, week streak, skins earned.
struct QuestStats: View {
    var progress: QuestProgress

    var body: some View {
        // Three short numbers, not reading matter: one row, capped so it
        // still fits a 375 pt screen at the largest sizes.
        HStack(spacing: 0) {
            stat("\(progress.questsDone)", "Quests done")
            divider
            stat("\(progress.weekStreak)", "Week streak")
            divider
            stat("\(progress.skins.count)", "Skins earned")
        }
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var divider: some View {
        Rectangle().fill(Color(.separator)).frame(width: 0.5).padding(.vertical, 4).padding(.horizontal, 12)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.system(.title2, design: .rounded).weight(.bold))
            Text(label).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The header folded into the nav bar once it scrolls away.
struct CollapsedQuestHeader: View {
    var progress: QuestProgress

    var body: some View {
        let level = progress.level
        // The level and XP are the point; the bar gives way first.
        HStack(spacing: 10) {
            QuestRankBadge(tier: progress.badge, size: 22)
            Text("Level \(level.level)").font(.subheadline.weight(.semibold)).fixedSize()
            XPBar(fraction: level.fraction, height: 6).frame(minWidth: 24, maxWidth: 150)
            Text(QuestText.xp(progress))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level.level), \(QuestText.spokenXP(progress))")
    }
}
