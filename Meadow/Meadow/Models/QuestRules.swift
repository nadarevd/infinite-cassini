import Foundation

// The quest rules, mirrored from 028_quests.sql. Change one, change both:
// QuestRulesTests pins the numbers the SQL checks pin.

/// Where somebody is between two levels.
struct LevelProgress: Hashable, Sendable {
    var level: Int
    /// XP earned since this level began.
    var xpIntoLevel: Int
    /// XP this level takes in all; 0 at the cap.
    var xpForLevel: Int

    var isMax: Bool { level >= QuestLevels.cap }
    var xpToNext: Int { max(0, xpForLevel - xpIntoLevel) }
    var fraction: Double { isMax ? 1 : Double(xpIntoLevel) / Double(max(1, xpForLevel)) }
}

enum QuestLevels {
    static let cap = 50

    /// XP from `level` to the next: 100 + 25 × (level − 1).
    static func xpForLevel(_ level: Int) -> Int { 100 + 25 * (level - 1) }

    /// XP from level 1 to `level`. 34,300 at the cap.
    static func totalXP(toReach level: Int) -> Int {
        let steps = max(0, level - 1)
        return 100 * steps + 25 * steps * (steps - 1) / 2
    }

    static func level(forXP xp: Int) -> Int {
        (1...cap).last { totalXP(toReach: $0) <= xp } ?? 1
    }

    static func progress(forXP xp: Int) -> LevelProgress {
        let level = level(forXP: xp)
        guard level < cap else { return LevelProgress(level: cap, xpIntoLevel: 0, xpForLevel: 0) }
        return LevelProgress(level: level, xpIntoLevel: xp - totalXP(toReach: level), xpForLevel: xpForLevel(level))
    }

    /// How far from this badge tier to the next, by XP: the ring around the
    /// badge. Full at the last tier.
    static func tierFraction(forXP xp: Int) -> Double {
        let level = level(forXP: xp)
        guard let next = RankTier.next(after: level) else { return 1 }
        let from = totalXP(toReach: RankTier.forLevel(level)?.minLevel ?? 1)
        let to = totalXP(toReach: next.minLevel)
        return Double(xp - from) / Double(to - from)
    }

    /// Levels that grant a marker skin, and the tier of each.
    /// Each tier is the mapped skin's catalogue rarity (MarkerSkins.json), so
    /// the label never promises more or less than the skin that arrives.
    static let skinSlots: [Int: SkinTier] = [3: .rare, 8: .rare, 12: .rare, 18: .epic,
                                              25: .epic, 35: .epic, 45: .epic, 50: .legendary]

    /// The skin each reward slot grants. Mirrors 030's `quest_skin_slots`
    /// (the mapping table and its reasons are there); change one, change both.
    static let skinBySlot: [String: MarkerSkin] = [
        "level-3": .brushedSilver, "level-8": .liquidGlass,
        "level-12": .frostedGlass, "level-18": .metallicGold,
        "level-25": .polishedChrome, "level-35": .iridescent,
        "level-45": .sparkle, "level-50": .cherryBlossom,
        "quest-walk-2000": .frostedGlass, "quest-plant-25": .eldertree,
        "quest-walk-50k": .iridescent, "quest-nbhd-10": .sparkle
    ]
}

/// The rank badges (Figma `Quest/Rank Badge`). Nobody has one below level 5.
enum RankTier: String, CaseIterable, Codable, Hashable, Sendable {
    case seed, sprout, bud, bloom, sapling, heartwood, oldGrove = "old-grove"

    var minLevel: Int {
        switch self {
        case .seed: 5
        case .sprout: 10
        case .bud: 15
        case .bloom: 20
        case .sapling: 30
        case .heartwood: 40
        case .oldGrove: 50
        }
    }

    var title: String {
        switch self {
        case .oldGrove: "Old Grove"
        default: rawValue.capitalized
        }
    }

    static func forLevel(_ level: Int) -> RankTier? {
        allCases.last { $0.minLevel <= level }
    }

    /// The tier after the one `level` has, if any.
    static func next(after level: Int) -> RankTier? {
        allCases.first { $0.minLevel > level }
    }

    /// The vector asset (`QuestBadge/<rank>-full` or `-compact`).
    static func assetName(_ tier: RankTier?, full: Bool) -> String {
        "QuestBadge/\(tier?.rawValue ?? "no-badge")-\(full ? "full" : "compact")"
    }
}

/// What a quest counts. The same names as 028's `metric` column.
enum QuestMetric: String, Codable, Sendable {
    case collected, plants, likes, genres, neighbourhoods
    case walkMeters = "walk_m"
    case weeklyDone = "weekly_done"
}

struct QuestDefinition: Sendable {
    var id: String
    var cadence: QuestCadence
    var title: String
    var detail: String
    var symbolName: String
    var metric: QuestMetric
    var target: Int
    var xp: Int
    var skinTier: SkinTier?

    func quest(progress: Int, claimedAt: Date?) -> Quest {
        Quest(id: id, cadence: cadence, title: title, detail: detail, symbolName: symbolName,
              target: target, progress: progress, xp: xp, skinTier: skinTier, claimedAt: claimedAt)
    }
}

enum QuestFactory {
    /// Whether the last board came from a server that grants rewards. Views
    /// outside the sheet (feed rows) read it; `QuestCenter` sets it.
    @MainActor static var rewardsAreGranted = false

    /// Everyone's day and week, in UTC: the same instant everywhere, and the
    /// one the server's `meadow_day_start()` and `meadow_week_start()` use.
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .gmt
        return calendar
    }()

    static func dayStart(_ now: Date = .now) -> Date { utc.startOfDay(for: now) }

    static func weekStart(_ now: Date = .now) -> Date {
        utc.date(from: utc.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) ?? now
    }

    static var currentWeekStart: Date { weekStart() }

    static func nextDailyReset(_ now: Date = .now) -> Date {
        utc.date(byAdding: .day, value: 1, to: dayStart(now)) ?? now
    }

    static func nextWeeklyReset(_ now: Date = .now) -> Date {
        utc.date(byAdding: .weekOfYear, value: 1, to: weekStart(now)) ?? now
    }

    static let dailyPool: [QuestDefinition] = [
        .init(id: "daily-collect", cadence: .daily, title: "Collect a seed", detail: "Walk up to one on the map",
              symbolName: "basket", metric: .collected, target: 1, xp: 20),
        .init(id: "daily-plant", cadence: .daily, title: "Plant a seed", detail: "Pin a song where you are",
              symbolName: "leaf", metric: .plants, target: 1, xp: 20),
        .init(id: "daily-walk", cadence: .daily, title: "Walk 500 m", detail: "With Meadow open",
              symbolName: "figure.walk", metric: .walkMeters, target: 500, xp: 20),
        .init(id: "daily-like", cadence: .daily, title: "Like 2 seeds", detail: "From other planters",
              symbolName: "heart", metric: .likes, target: 2, xp: 20)
    ]

    /// Ids kept from the board the app shipped with, so old and new agree.
    static let weekly: [QuestDefinition] = [
        .init(id: "collect-5", cadence: .weekly, title: "Forager", detail: "seeds collected",
              symbolName: "basket", metric: .collected, target: 5, xp: 60),
        .init(id: "plant-3", cadence: .weekly, title: "Green Thumb", detail: "seeds planted",
              symbolName: "leaf", metric: .plants, target: 3, xp: 60),
        .init(id: "walk-2000", cadence: .weekly, title: "Wanderer", detail: "km",
              symbolName: "figure.walk", metric: .walkMeters, target: 2000, xp: 80, skinTier: .rare),
        .init(id: "genres-3", cadence: .weekly, title: "Eclectic Ears", detail: "genres",
              symbolName: "music.note", metric: .genres, target: 3, xp: 50),
        .init(id: "like-5", cadence: .weekly, title: "Good Neighbour", detail: "seeds liked",
              symbolName: "heart", metric: .likes, target: 5, xp: 40),
        .init(id: "weekly-all", cadence: .weekly, title: "All five done", detail: "weekly quests",
              symbolName: "star", metric: .weeklyDone, target: 5, xp: 50)
    ]

    static let milestones: [QuestDefinition] = [
        .init(id: "first-seed", cadence: .milestone, title: "Plant your first seed", detail: "Pin a song where you are",
              symbolName: "leaf", metric: .plants, target: 1, xp: 50),
        .init(id: "plant-25", cadence: .milestone, title: "Plant 25 seeds", detail: "",
              symbolName: "leaf", metric: .plants, target: 25, xp: 250, skinTier: .rare),
        .init(id: "collect-100", cadence: .milestone, title: "Collect 100 seeds", detail: "",
              symbolName: "basket", metric: .collected, target: 100, xp: 400),
        .init(id: "walk-50k", cadence: .milestone, title: "Walk 50 km", detail: "",
              symbolName: "figure.walk", metric: .walkMeters, target: 50_000, xp: 400, skinTier: .epic),
        .init(id: "nbhd-10", cadence: .milestone, title: "Seeds in 10 neighbourhoods", detail: "",
              symbolName: "map", metric: .neighbourhoods, target: 10, xp: 300, skinTier: .epic)
    ]

    /// The daily quest left out on `day`: pool[(days since 1970) mod 4].
    static func dailySkipped(on day: Date) -> String {
        let days = Int((dayStart(day).timeIntervalSince1970 / 86_400).rounded())
        return dailyPool[((days % dailyPool.count) + dailyPool.count) % dailyPool.count].id
    }

    static func todaysDailies(_ now: Date = .now) -> [QuestDefinition] {
        let skipped = dailySkipped(on: now)
        return dailyPool.filter { $0.id != skipped }
    }

    static func live(_ now: Date = .now) -> [QuestDefinition] {
        todaysDailies(now) + weekly + milestones
    }

    static func definition(_ id: String) -> QuestDefinition? {
        (dailyPool + weekly + milestones).first { $0.id == id }
    }

    /// When a cadence's current period began. Milestones have one, forever.
    static func periodStart(_ cadence: QuestCadence, now: Date = .now) -> Date {
        switch cadence {
        case .daily: dayStart(now)
        case .weekly: weekStart(now)
        case .milestone: .distantPast
        }
    }
}
