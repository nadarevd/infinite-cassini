import Foundation

/// The Quests sheet's sections, worked out from a board, as the Figma frames
/// lay them out (Filled, Scrolled, New user, Today done).
struct QuestSections: Equatable {
    /// "First steps" for a newcomer, "Today" otherwise.
    var todayTitle: String
    var today: [Quest]
    /// Every daily claimed: "All done for today" instead of rows.
    var todayDone: Bool
    var weekly: [Quest]
    var milestones: [Quest]
    /// The next badge, as the last milestone row ("Sapling badge").
    var nextBadge: RankTier?
    var completed: [CompletedQuest]
    var showsStats: Bool

    /// `keep`: claimed since the sheet opened. Those stay in place.
    init(board: QuestBoard, keep: Set<String> = []) {
        let open = board.quests.filter { $0.claimedAt == nil || keep.contains($0.id) }
        let dailies = board.quests(.daily)
        let newcomer = board.isNewcomer && board.grantsRewards
        let firstSeed = open.filter { $0.id == "first-seed" }
        todayTitle = newcomer ? "First steps" : "Today"
        today = (newcomer ? firstSeed : []) + open.filter { $0.cadence == .daily }
        todayDone = !dailies.isEmpty && dailies.allSatisfy { $0.claimedAt != nil && !keep.contains($0.id) }
        weekly = open.filter { $0.cadence == .weekly }
        milestones = open.filter { $0.cadence == .milestone && !(newcomer && $0.id == "first-seed") }
        nextBadge = board.grantsRewards ? RankTier.next(after: board.progress.level.level) : nil
        completed = board.progress.recentClaims
        showsStats = board.grantsRewards && !newcomer
    }
}

/// The words on a quest row.
enum QuestText {
    /// "3 of 5 seeds collected", "320 of 500 m", "1.4 of 2 km",
    /// "Done · 20 XP waiting"; a newcomer's one-step quests give a hint.
    static func subtitle(_ quest: Quest, newcomer: Bool, grantsRewards: Bool) -> String {
        switch quest.state {
        case .ready:
            return grantsRewards ? "Done · \(quest.xp) XP waiting" : "Done"
        case .claimed:
            return done(quest)
        case .inProgress:
            if newcomer && quest.target == 1 && !quest.detail.isEmpty { return quest.detail }
            return "\(amount(quest.progress, quest)) of \(amount(quest.target, quest))\(unit(quest))"
        }
    }

    /// The subtitle as VoiceOver says it: units on every count ("0 of 2
    /// likes"), where the screen leaves the daily ones bare.
    static func spokenSubtitle(_ quest: Quest, newcomer: Bool, grantsRewards: Bool) -> String {
        guard quest.state == .inProgress, !(newcomer && quest.target == 1 && !quest.detail.isEmpty),
              !isWalk(quest), unit(quest).isEmpty else {
            return subtitle(quest, newcomer: newcomer, grantsRewards: grantsRewards)
        }
        return "\(quest.progress) of \(quest.target) \(spokenUnit(quest))"
    }

    /// "480 of 650 XP", for VoiceOver; the screen writes a slash.
    static func spokenXP(_ progress: QuestProgress) -> String {
        let level = progress.level
        return level.isMax ? "\(progress.xp) XP" : "\(level.xpIntoLevel) of \(level.xpForLevel) XP"
    }

    private static func spokenUnit(_ quest: Quest) -> String {
        switch quest.symbolName {
        case "basket": "seeds collected"
        case "leaf": "seeds planted"
        case "heart": "likes"
        case "music.note": "genres"
        case "map": "neighbourhoods"
        default: "done"
        }
    }

    /// "+20 XP" while open, "20 XP" once claimed.
    static func reward(_ quest: Quest) -> String {
        quest.state == .claimed ? "\(quest.xp) XP" : "+\(quest.xp) XP"
    }

    /// "Today", "Yesterday", or the date, for a Completed row.
    static func claimedWhen(_ date: Date, now: Date = .now) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// "New in 5 h", "New in 12 min".
    static func resetsIn(_ reset: Date, now: Date = .now) -> String {
        let minutes = max(1, Int(reset.timeIntervalSince(now) / 60))
        return minutes >= 60 ? "New in \(minutes / 60) h" : "New in \(minutes) min"
    }

    /// "480 / 650 XP", or the total at the top level.
    static func xp(_ progress: QuestProgress) -> String {
        let level = progress.level
        return level.isMax ? "\(progress.xp) XP" : "\(level.xpIntoLevel) / \(level.xpForLevel) XP"
    }

    /// "Three new quests in 5 h 12 min."
    static func allDoneDetail(_ reset: Date, now: Date = .now) -> String {
        let minutes = max(1, Int(reset.timeIntervalSince(now) / 60))
        let span = minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
        return "Three new quests in \(span)."
    }

    private static func isWalk(_ quest: Quest) -> Bool { quest.symbolName == "figure.walk" }

    private static func amount(_ value: Int, _ quest: Quest) -> String {
        guard isWalk(quest), quest.target >= 1000 else { return "\(value)" }
        return (Double(value) / 1000).formatted(.number.precision(.fractionLength(0...1)))
    }

    private static func unit(_ quest: Quest) -> String {
        if isWalk(quest) { return quest.target >= 1000 ? " km" : " m" }
        return quest.cadence == .weekly && !quest.detail.isEmpty ? " \(quest.detail)" : ""
    }

    private static func done(_ quest: Quest) -> String {
        if isWalk(quest) { return "\(amount(quest.target, quest))\(unit(quest))" }
        return quest.cadence == .weekly && !quest.detail.isEmpty ? "\(quest.target) \(quest.detail)" : "Done"
    }
}
