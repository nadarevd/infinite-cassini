import SwiftUI

/// The Quests sheet (Figma Meadow/Quests): level and badge, today's three,
/// this week's board, milestones, and what you have claimed.
struct QuestsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var headerHidden = false
    @State private var showsAllCompleted = false

    private var center: QuestCenter { model.quests }

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    content
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                        .padding(.bottom, 40)
                }
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentOffset.y + $0.contentInsets.top > 200
                } action: { _, hidden in
                    headerHidden = hidden
                }
                .task(id: center.scrollTarget) {
                    guard let target = center.scrollTarget else { return }
                    try? await Task.sleep(for: .milliseconds(400))
                    // Below the sticky header that appears once the top scrolls away.
                    withAnimation { reader.scrollTo(target, anchor: UnitPoint(x: 0.5, y: 0.2)) }
                    center.scrollTarget = nil
                }
            }
            .background(Meadow.Quest.sheet)
            .navigationTitle("Quests")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { collapsedHeader }
            .refreshable { model.refreshQuests() }
        }
        .sensoryFeedback(.increase, trigger: center.xpLanded)
        .onAppear {
            center.sheetOpened()
            model.refreshQuests()
        }
        .fullScreenCover(item: Binding(get: { center.celebration }, set: { center.celebration = $0 })) { celebration in
            QuestCelebrationView(celebration: celebration)
        }
    }

    @ViewBuilder private var content: some View {
        if let board = center.board {
            VStack(alignment: .leading, spacing: 26) {
                if board.grantsRewards {
                    QuestHeader(progress: board.progress, syncedAt: center.load == .failed ? board.syncedAt : nil)
                }
                if center.load == .failed {
                    QuestsOfflineMessage { model.refreshQuests() }
                } else {
                    QuestSectionsView(board: board, sections: QuestSections(board: board, keep: center.claimedThisOpen),
                                      showsAllCompleted: $showsAllCompleted)
                }
            }
        } else if center.load == .failed {
            QuestsOfflineMessage { model.refreshQuests() }
        } else {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
        }
    }

    @ViewBuilder private var collapsedHeader: some View {
        if headerHidden, let board = center.board, board.grantsRewards {
            VStack(spacing: 0) {
                CollapsedQuestHeader(progress: board.progress)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                Divider()
            }
            .background(Meadow.Quest.sheet)
            .transition(.opacity)
        }
    }
}

/// The board's sections, in the frames' order.
private struct QuestSectionsView: View {
    @Environment(AppModel.self) private var model
    var board: QuestBoard
    var sections: QuestSections
    @Binding var showsAllCompleted: Bool

    var body: some View {
        if sections.showsStats { QuestStats(progress: board.progress) }
        if board.grantsRewards { todaySection }
        section("This week", trailing: "New Monday", quests: sections.weekly)
        if board.grantsRewards { milestonesSection }
        if !model.quests.openSocial.isEmpty { communitySection }
        if !sections.completed.isEmpty { completedSection }
    }

    @ViewBuilder private var todaySection: some View {
        let reset = QuestFactory.nextDailyReset()
        if sections.todayDone {
            VStack(alignment: .leading, spacing: 2) {
                QuestSectionHeader(title: "Today", trailing: "3 of 3")
                VStack(alignment: .leading, spacing: 6) {
                    Text("All done for today").font(.headline)
                    Text(QuestText.allDoneDetail(reset)).font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            }
        } else {
            section(sections.todayTitle, trailing: sections.todayTitle == "Today" ? QuestText.resetsIn(reset) : nil,
                    quests: sections.today)
        }
    }

    @ViewBuilder private var milestonesSection: some View {
        if !sections.milestones.isEmpty || sections.nextBadge != nil {
            VStack(alignment: .leading, spacing: 0) {
                QuestSectionHeader(title: "Milestones", trailing: "Once only")
                rows(sections.milestones)
                if let tier = sections.nextBadge {
                    if !sections.milestones.isEmpty { QuestDivider() }
                    NextBadgeRow(tier: tier, level: board.progress.level.level)
                }
            }
        }
    }

    /// "Meet the community" (054): visit Meadow's pages. Opening one is the
    /// whole quest; the words never ask anyone to follow or join.
    private var communitySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            QuestSectionHeader(title: "Meet the community", trailing: "Once only")
            ForEach(Array(model.quests.openSocial.enumerated()), id: \.element.id) { index, quest in
                if index > 0 { QuestDivider() }
                SocialQuestRow(quest: quest, isOpening: model.quests.claiming.contains(quest.id))
                    .id(quest.id)
            }
        }
    }

    private var completedSection: some View {
        let shown = showsAllCompleted ? sections.completed : Array(sections.completed.prefix(2))
        return VStack(alignment: .leading, spacing: 0) {
            QuestSectionHeader(title: "Completed", trailing: "\(sections.completed.count)")
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, quest in
                if index > 0 { QuestDivider() }
                CompletedQuestRow(quest: quest)
            }
            if sections.completed.count > shown.count {
                Button("Show all \(sections.completed.count)") { showsAllCompleted = true }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.link)
                    .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private func section(_ title: String, trailing: String?, quests: [Quest]) -> some View {
        if !quests.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                QuestSectionHeader(title: title, trailing: trailing)
                rows(quests)
            }
        }
    }

    private func rows(_ quests: [Quest]) -> some View {
        ForEach(Array(quests.enumerated()), id: \.element.id) { index, quest in
            if index > 0 { QuestDivider() }
            QuestRow(quest: board.offering(quest), newcomer: board.isNewcomer, grantsRewards: board.grantsRewards,
                     isClaiming: model.quests.claiming.contains(quest.id)) {
                Task {
                    let skinsBefore = model.quests.board?.progress.skins.count ?? 0
                    // claim_quest does not name nameplates it grants; what
                    // you own before and after does (CONTRACT.md).
                    let platesBefore = try? await model.backend.ownedNameplates()
                    if let message = await model.quests.claim(quest) {
                        model.toasts.error(message)
                        return
                    }
                    if let platesBefore, let platesAfter = try? await model.backend.ownedNameplates() {
                        await model.nameplates.load()
                        model.quests.reveal(nameplates: NameplateRewards.newlyEarned(
                            before: platesBefore, after: platesAfter, catalog: model.nameplates.catalog), from: quest)
                    }
                    if (model.quests.board?.progress.skins.count ?? 0) > skinsBefore {
                        // A quest skin can arrive without a level-up, and then no
                        // celebration refreshes what you own; the picker would
                        // not offer it until something else did.
                        try? await model.refreshOwnedMarkerSkins()
                    }
                }
            }
            .equatable()
            .id(quest.id)
        }
    }
}

struct QuestSectionHeader: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var title: String
    var trailing: String?

    var body: some View {
        // Stacked at accessibility sizes, so neither side hyphenates.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        layout {
            Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            if let trailing { Text(trailing).font(.footnote).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
    }
}

/// The hairline between rows, starting under the text as the frames draw it.
private struct QuestDivider: View {
    var body: some View {
        Rectangle().fill(Color(.separator)).frame(height: 0.5).padding(.leading, 58)
    }
}

/// "Quests didn't load" (Figma Offline), with Try again.
struct QuestsOfflineMessage: View {
    var retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "icloud.slash").font(.title2).foregroundStyle(.secondary).accessibilityHidden(true)
            Text("Quests didn't load").font(.headline)
            Text("Your progress is safe. Meadow counts it again when you're back online.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button(action: retry) {
                Text("Try again")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.link)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(Color(.tertiarySystemFill), in: Capsule())
            }
            .buttonStyle(.pressable)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
