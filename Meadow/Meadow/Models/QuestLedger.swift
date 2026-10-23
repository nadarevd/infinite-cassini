import Foundation

/// What quests count, as the device knows it. The mock builds it from its
/// world; an older server without 028 gets it from the app's own lists.
struct QuestActivity: Sendable {
    struct Collection: Sendable { var at: Date; var genre: String? }
    struct Planting: Sendable { var at: Date; var placeIDs: [String] }

    var collected: [Collection] = []
    var planted: [Planting] = []
    var likes: [Date] = []
    /// Metres walked per UTC day, keyed by the day's start.
    var walkedByDay: [Date: Int] = [:]

    func count(_ metric: QuestMetric, since start: Date) -> Int {
        switch metric {
        case .collected: collected.filter { $0.at >= start }.count
        case .plants: planted.filter { $0.at >= start }.count
        case .likes: likes.filter { $0 >= start }.count
        case .genres: Set(collected.filter { $0.at >= start }.compactMap(\.genre)).count
        case .neighbourhoods:
            Set(planted.filter { $0.at >= start }.flatMap(\.placeIDs).filter { $0.hasPrefix("nbhd:") }).count
        case .walkMeters: walkedByDay.filter { $0.key >= QuestFactory.dayStart(start) }.values.reduce(0, +)
        case .weeklyDone: 0
        }
    }
}

/// The XP ledger the mock keeps, with the server's rules: one claim per
/// quest per period, XP only from a finished quest, skins at level slots.
struct QuestLedger: Codable, Sendable {
    struct Entry: Codable, Hashable, Sendable {
        var questID: String
        var period: Date
        var xp: Int
        var claimedAt: Date
    }

    enum ClaimError: LocalizedError, Equatable {
        case notOpen, notFinished

        var errorDescription: String? {
            switch self {
            case .notOpen: "That quest is not open right now."
            case .notFinished: "That quest is not finished yet."
            }
        }
    }

    var entries: [Entry] = []
    var skins: [SkinReward] = []
    var showBadge = true
    var walkedByDay: [Date: Int] = [:]

    var xp: Int { entries.reduce(0) { $0 + $1.xp } }

    func claimedAt(_ id: String, period: Date) -> Date? {
        entries.first { $0.questID == id && $0.period == period }?.claimedAt
    }

    /// The live board for `activity` at `now`.
    func quests(activity: QuestActivity, now: Date = .now) -> [Quest] {
        let measured = QuestFactory.live(now).map { definition -> Quest in
            let start = QuestFactory.periodStart(definition.cadence, now: now)
            return definition.quest(progress: activity.count(definition.metric, since: start),
                                    claimedAt: claimedAt(definition.id, period: start))
        }
        let weeklyDone = measured.filter {
            $0.cadence == .weekly && $0.id != "weekly-all" && $0.progress >= $0.target
        }.count
        return measured.map { quest in
            var quest = quest
            if quest.id == "weekly-all" { quest.progress = weeklyDone }
            return quest
        }
    }

    func progress(now: Date = .now) -> QuestProgress {
        let recent = entries.sorted { $0.claimedAt > $1.claimedAt }.prefix(30).compactMap { entry in
            if let social = SocialQuest.demo.first(where: { $0.id == entry.questID }) {
                return CompletedQuest(questID: entry.questID, title: social.title, symbolName: social.symbolName,
                                      xp: entry.xp, claimedAt: entry.claimedAt)
            }
            return QuestFactory.definition(entry.questID).map {
                CompletedQuest(questID: entry.questID, title: $0.title, symbolName: $0.symbolName,
                               xp: entry.xp, claimedAt: entry.claimedAt)
            }
        }
        return QuestProgress(xp: xp, showBadge: showBadge, questsDone: entries.count,
                             weekStreak: weekStreak(now: now), skins: skins, recentClaims: recent)
    }

    /// Consecutive weeks with a claim, ending this week, or last week while
    /// this one is still empty, as 028's `my_progress()` counts them.
    func weekStreak(now: Date = .now) -> Int {
        let weeks = Set(entries.map { QuestFactory.weekStart($0.claimedAt) })
        var week = QuestFactory.weekStart(now)
        if !weeks.contains(week) { week = week.addingTimeInterval(-7 * 86_400) }
        var streak = 0
        while weeks.contains(week) {
            streak += 1
            week = QuestFactory.weekStart(week.addingTimeInterval(-3 * 86_400))
        }
        return streak
    }

    /// Claims `id`. A second claim in the same period grants nothing and
    /// answers the current state, like the server's.
    mutating func claim(_ id: String, activity: QuestActivity, now: Date = .now) throws -> QuestClaim {
        guard let quest = quests(activity: activity, now: now).first(where: { $0.id == id }),
              let definition = QuestFactory.definition(id) else { throw ClaimError.notOpen }
        let before = QuestLevels.level(forXP: xp)
        switch quest.state {
        case .inProgress: throw ClaimError.notFinished
        case .claimed: return QuestClaim(xpGained: 0, xp: xp, previousLevel: before, level: before, newSkins: [])
        case .ready: break
        }
        entries.append(Entry(questID: id, period: QuestFactory.periodStart(quest.cadence, now: now),
                             xp: quest.xp, claimedAt: now))
        let after = QuestLevels.level(forXP: xp)
        var slots = QuestLevels.skinSlots.filter { $0.key > before && $0.key <= after }
            .sorted { $0.key < $1.key }
            .map { SkinReward(slot: "level-\($0.key)", tier: $0.value) }
        if let tier = definition.skinTier { slots.append(SkinReward(slot: "quest-\(id)", tier: tier)) }
        for index in slots.indices { slots[index].skinID = QuestLevels.skinBySlot[slots[index].slot]?.rawValue }
        let granted = slots.filter { slot in !skins.contains { $0.slot == slot.slot } }
        skins += granted
        return QuestClaim(xpGained: quest.xp, xp: xp, previousLevel: before, level: after, newSkins: granted)
    }

    /// The period of a once-only claim, 1970-01-01 as 028 and 054 store it.
    static let oncePeriod = Date(timeIntervalSince1970: 0)

    /// Opens a social quest (054): grants its XP once, then nothing.
    mutating func open(_ quest: SocialQuest, now: Date = .now) -> QuestClaim {
        let before = QuestLevels.level(forXP: xp)
        guard claimedAt(quest.id, period: Self.oncePeriod) == nil else {
            return QuestClaim(xpGained: 0, xp: xp, previousLevel: before, level: before, newSkins: [])
        }
        entries.append(Entry(questID: quest.id, period: Self.oncePeriod, xp: quest.xp, claimedAt: now))
        let after = QuestLevels.level(forXP: xp)
        var slots = QuestLevels.skinSlots.filter { $0.key > before && $0.key <= after }
            .map { SkinReward(slot: "level-\($0.key)", tier: $0.value) }
        for index in slots.indices { slots[index].skinID = QuestLevels.skinBySlot[slots[index].slot]?.rawValue }
        let granted = slots.filter { slot in !skins.contains { $0.slot == slot.slot } }
        skins += granted
        return QuestClaim(xpGained: quest.xp, xp: xp, previousLevel: before, level: after, newSkins: granted)
    }

    /// Today's walk only grows, capped at 60 km, as `record_walk` does.
    mutating func recordWalk(meters: Int, now: Date = .now) {
        let day = QuestFactory.dayStart(now)
        walkedByDay[day] = max(walkedByDay[day] ?? 0, min(max(0, meters), 60_000))
    }
}
