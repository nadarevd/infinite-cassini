import Foundation
import Observation

/// What the sheet celebrates after a claim crosses a level.
enum QuestCelebration: Identifiable, Hashable {
    /// The level reached, the XP to the one after, and the skins it granted.
    case levelUp(level: Int, xpToNext: Int, skins: [SkinReward])
    /// Replaces the level-up when the level also earns a badge tier.
    case tierUp(RankTier, level: Int)
    /// A claim that granted a fantasy nameplate and no level.
    case nameplate(String)

    var id: String {
        switch self {
        case .levelUp(let level, _, _): "level-\(level)"
        case .tierUp(let tier, _): "tier-\(tier.rawValue)"
        case .nameplate(let id): "nameplate-\(id)"
        }
    }
}

/// The toast that drops under Explore's top bar when quests finish.
struct QuestToast: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var subtitle: String
    /// The quest to scroll to when tapped; nil when several collapsed.
    var questID: String?

    /// One quest names itself; several at once collapse into one line.
    static func make(for quests: [Quest], grantsRewards: Bool) -> QuestToast? {
        guard let first = quests.first else { return nil }
        if quests.count == 1 {
            return QuestToast(title: "\(first.title) complete",
                              subtitle: grantsRewards ? "Claim \(first.xp) XP in Quests" : "See it in Quests",
                              questID: first.id)
        }
        return QuestToast(title: "\(quests.count) quests complete",
                          subtitle: grantsRewards ? "Claim them in Quests" : "See them in Quests", questID: nil)
    }
}

/// Quests: the board, claims, celebrations and the Explore toast. The server
/// is the source of truth; this holds the last board it answered, so the
/// sheet can show it with "Last synced" while offline.
@MainActor
@Observable
final class QuestCenter {
    enum Load: Equatable { case idle, loading, loaded, failed }

    unowned let backend: MeadowBackend

    private(set) var board: QuestBoard?
    private(set) var load: Load = .idle
    /// Claimed since the sheet opened. They keep their place, with a grey
    /// check, until the next open moves them to Completed.
    private(set) var claimedThisOpen: Set<String> = []
    private(set) var claiming: Set<String> = []
    var celebration: QuestCelebration?
    /// The quest whose claim opened `celebration`, shown with its mission art.
    private(set) var celebratedQuest: Quest?
    /// Fantasy nameplates the last claim granted, revealed with its
    /// celebration (or as one of their own when it crossed no level).
    private(set) var revealedNameplates: [String] = []
    var toast: QuestToast?
    /// Set by a toast tap: the sheet scrolls to this quest once it opens.
    var scrollTarget: String?
    /// Bumped when a claim's XP lands, for the `.increase` haptic.
    private(set) var xpLanded = 0

    /// Quest-and-period keys already announced, so a quest finishes once.
    private var announced: Set<String>
    private static let announcedKey = "meadow.completedQuests"

    init(backend: MeadowBackend) {
        self.backend = backend
        announced = Set(UserDefaults.standard.stringArray(forKey: Self.announcedKey) ?? [])
    }

    var readyCount: Int { board?.readyCount ?? 0 }

    /// Your badge as others see it, once a board that grants has loaded.
    var shownBadge: RankTier?? {
        guard let board, board.grantsRewards else { return nil }
        return .some(board.progress.showBadge ? board.progress.badge : nil)
    }

    /// Reloads the board. `walkedToday` goes to the server first, so the walk
    /// quests count it; `fallback` is what an older server without 028 gets
    /// instead (the app's own counts, no XP).
    func refresh(walkedToday: Int, fallback: () async -> QuestActivity) async {
        if board == nil { load = .loading }
        // Sent again on every refresh, and a day's total only grows, so a
        // lost send costs nothing; the board below reports real failures.
        try? await backend.recordWalk(meters: walkedToday)
        do {
            var fresh = try await backend.questBoard()
            // A server without 054, or a failed read, shows no social
            // quests rather than failing the board.
            fresh.social = (try? await backend.socialQuests()) ?? []
            apply(fresh)
        } catch MeadowBackendError.unsupported {
            apply(Self.localBoard(activity: await fallback()))
        } catch {
            // Keep the last board: the sheet shows it as of `syncedAt`.
            load = .failed
        }
    }

    /// Called when the sheet opens: claimed quests move to Completed now.
    func sheetOpened() { claimedThisOpen = [] }

    /// Without 028 the board is the weekly five the app always counted, with
    /// nothing claimable and no reward named.
    nonisolated static func localBoard(activity: QuestActivity, now: Date = .now) -> QuestBoard {
        let weekly = QuestLedger().quests(activity: activity, now: now)
            .filter { $0.cadence == .weekly && $0.id != "weekly-all" }
        return QuestBoard(quests: weekly, progress: QuestProgress(), grantsRewards: false, syncedAt: now)
    }

    private func apply(_ fresh: QuestBoard) {
        let finished = fresh.quests.filter { $0.state == .ready || (!fresh.grantsRewards && $0.progress >= $0.target) }
        let new = finished.filter { !announced.contains(key($0, now: fresh.syncedAt)) }
        if !new.isEmpty {
            announced.formUnion(new.map { key($0, now: fresh.syncedAt) })
            UserDefaults.standard.set(Array(announced), forKey: Self.announcedKey)
            toast = QuestToast.make(for: new, grantsRewards: fresh.grantsRewards)
        }
        board = fresh
        load = .loaded
        QuestFactory.rewardsAreGranted = fresh.grantsRewards
    }

    private func key(_ quest: Quest, now: Date) -> String {
        "\(quest.id)@\(Int(QuestFactory.periodStart(quest.cadence, now: now).timeIntervalSince1970))"
    }

    /// Claims one quest. Returns the error text for the caller's toast.
    func claim(_ quest: Quest) async -> String? {
        guard board?.grantsRewards == true, claiming.insert(quest.id).inserted else { return nil }
        defer { claiming.remove(quest.id) }
        do {
            let result = try await backend.claimQuest(quest.id)
            fold(result, into: quest.id)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// The social quests to show: not done yet, or done since the sheet
    /// opened (they keep their place with a grey check, like a claim).
    var openSocial: [SocialQuest] {
        guard let board, board.grantsRewards else { return [] }
        return board.social.filter { !$0.isDone || claimedThisOpen.contains($0.id) }
    }

    /// Called once the quest's link has opened (`openURL` accepted it). The
    /// reward is for opening the page from Meadow; nothing is asked or
    /// checked about what happens there (App Review 3.2.2).
    func opened(_ quest: SocialQuest) async -> String? {
        guard board?.grantsRewards == true, !quest.isDone, claiming.insert(quest.id).inserted else { return nil }
        defer { claiming.remove(quest.id) }
        do {
            let result = try await backend.openSocialQuest(quest.id)
            if var board, let index = board.social.firstIndex(where: { $0.id == quest.id }) {
                board.social[index].claimedAt = board.social[index].claimedAt ?? .now
                if result.xpGained > 0 {
                    board.progress.recentClaims.insert(
                        CompletedQuest(questID: quest.id, title: quest.title, symbolName: quest.symbolName,
                                       xp: result.xpGained, claimedAt: .now), at: 0)
                }
                self.board = board
            }
            fold(result, into: quest.id)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// Reveals nameplates a claim granted (found by diffing `my_nameplates()`,
    /// since claim_quest does not name them).
    func reveal(nameplates ids: [String], from quest: Quest) {
        guard !ids.isEmpty else { return }
        revealedNameplates = ids
        if celebration == nil {
            celebratedQuest = board?.quests.first { $0.id == quest.id } ?? quest
            celebration = .nameplate(ids[0])
        }
    }

    private func fold(_ result: QuestClaim, into id: String) {
        revealedNameplates = []
        guard var board else { return }
        if let index = board.quests.firstIndex(where: { $0.id == id }) {
            board.quests[index].claimedAt = board.quests[index].claimedAt ?? .now
        }
        if result.xpGained > 0 { board.progress.questsDone += 1 }
        board.progress.xp = result.xp
        board.progress.skins += result.newSkins
        claimedThisOpen.insert(id)
        self.board = board
        xpLanded += 1
        guard result.level > result.previousLevel else { return }
        celebratedQuest = board.quests.first { $0.id == id } ?? board.social.first { $0.id == id }.map {
            Quest(id: $0.id, cadence: .milestone, title: $0.title, detail: $0.detail, symbolName: $0.symbolName,
                  target: 1, progress: 1, xp: $0.xp, claimedAt: $0.claimedAt)
        }
        if let tier = result.newTier {
            celebration = .tierUp(tier, level: result.level)
        } else {
            celebration = .levelUp(level: result.level, xpToNext: QuestLevels.progress(forXP: result.xp).xpToNext,
                                   skins: result.newSkins)
        }
    }

    func setBadgeVisible(_ visible: Bool) async -> String? {
        let before = board?.progress.showBadge ?? true
        board?.progress.showBadge = visible
        do {
            try await backend.setQuestBadgeVisible(visible)
            return nil
        } catch {
            board?.progress.showBadge = before
            return error.localizedDescription
        }
    }

    func clear() {
        board = nil
        load = .idle
        claimedThisOpen = []
        celebration = nil
        celebratedQuest = nil
        revealedNameplates = []
        toast = nil
        announced = []
        UserDefaults.standard.removeObject(forKey: Self.announcedKey)
    }

    #if DEBUG
    /// Autopilot screenshots: a fixed board, as the Figma frames draw it.
    func showFixture(_ board: QuestBoard, load: Load = .loaded, keep: Set<String> = [],
                     celebration: QuestCelebration? = nil, celebratedQuest: Quest? = nil) {
        self.board = board
        self.load = load
        claimedThisOpen = keep
        self.celebration = celebration
        self.celebratedQuest = celebratedQuest
        QuestFactory.rewardsAreGranted = board.grantsRewards
    }
    #endif
}
