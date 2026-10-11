import SwiftUI

/// Explore's trophy: same place and glyph as before, with a 3 pt ring of XP
/// to the next level and the green count of quests ready to claim.
struct QuestsButton: View {
    var progress: Double
    var ready: Int
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "trophy.fill")
                .font(.title3)
                .foregroundStyle(Meadow.accent)
                .frame(width: 40, height: 40)
        }
        .glassEffect(.regular, in: .circle)
        .overlay {
            ZStack {
                Circle().stroke(Meadow.Quest.track, lineWidth: 3)
                if progress > 0 {
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(Meadow.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: 45, height: 45)
            .allowsHitTesting(false)
        }
        .overlay(alignment: .topTrailing) {
            if ready > 0 {
                Text("\(ready)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Meadow.onBrand)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Meadow.accent, in: Capsule())
                    .offset(x: 8, y: -6)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel(ready > 0 ? "Quests, \(ready) ready to claim" : "Quests")
        .animation(.bouncy, value: ready)
    }
}

/// "Forager complete · Claim 60 XP in Quests": drops from under the top bar
/// for 3 s. Tap opens Quests at the quest; swipe up dismisses. Reduce Motion
/// fades it instead.
struct QuestToastView: View {
    var toast: QuestToast
    var open: () -> Void
    var dismiss: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Meadow.onBrand)
                    .frame(width: 36, height: 36)
                    .background(Meadow.accent, in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(toast.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(toast.subtitle).font(.footnote).foregroundStyle(.secondary)
                }
                .lineLimit(2)
            }
            .padding(.leading, 8)
            .padding(.trailing, 18)
            .padding(.vertical, 8)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular, in: .capsule)
        .gesture(DragGesture(minimumDistance: 10).onEnded { if $0.translation.height < -12 { dismiss() } })
        .sensoryFeedback(.success, trigger: toast.id)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Quests")
        .accessibilityAction(named: "Dismiss", dismiss)
        .task(id: toast.id) {
            AccessibilityNotification.Announcement("\(toast.title). \(toast.subtitle)").post()
            try? await Task.sleep(for: .seconds(3))
            dismiss()
        }
    }
}

/// The level row under your handle: "Level 23  ━━━━  Bloom ›". Opens Quests.
struct ProfileLevelRow: View {
    var progress: QuestProgress
    var open: () -> Void

    var body: some View {
        let level = progress.level
        Button(action: open) {
            // One line while it fits; otherwise the level, then the bar and tier
            // under it, in reading order.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { levelText; rest }
                VStack(alignment: .leading, spacing: 6) { levelText; HStack(spacing: 10) { rest } }
            }
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Level \(level.level)\(progress.badge.map { ", \($0.title) badge" } ?? "")")
        .accessibilityHint("Opens Quests")
    }

    private var levelText: some View {
        Text("Level \(progress.level.level)")
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(.primary)
            .fixedSize()
    }

    @ViewBuilder private var rest: some View {
        XPBar(fraction: progress.level.fraction, height: 6).frame(width: 96)
        if let badge = progress.badge {
            Text(badge.title).font(.subheadline).foregroundStyle(.secondary).fixedSize()
        }
        Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.tertiary)
    }
}
