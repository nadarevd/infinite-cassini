import Foundation

/// How often a quest comes back: every UTC day, every Monday, or never.
enum QuestCadence: String, Codable, Hashable, Sendable {
    case daily, weekly, milestone
}

/// The marker skin tiers the markers build names (Meadow/Markers). A quest
/// or a level grants a slot of a tier; which skin fills it is theirs.
enum SkinTier: String, Codable, Hashable, Sendable {
    case common, rare, epic, legendary

    /// "Rare skin", the second line under a quest's XP.
    var rewardLabel: String { "\(rawValue.capitalized) skin" }
}

/// One quest on the board, with progress the server evaluated (or the mock,
/// by the same rules).
struct Quest: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var cadence: QuestCadence
    var title: String
    var detail: String
    var symbolName: String
    var target: Int
    var progress: Int = 0
    var xp: Int
    var skinTier: SkinTier?
    var claimedAt: Date?

    var state: QuestState {
        if claimedAt != nil { return .claimed }
        return progress >= target ? .ready : .inProgress
    }

    var fraction: Double { target == 0 ? 0 : min(1, Double(progress) / Double(target)) }
}

/// The claim state machine: in progress until the target is met, then ready
/// until claimed, then claimed for good (for its period).
enum QuestState: Hashable, Sendable {
    case inProgress, ready, claimed
}

/// A skin granted by a level or a quest. `skinID` is nil only from a server
/// with 028 but not 030, whose slots name no skin yet.
struct SkinReward: Codable, Hashable, Sendable {
    var slot: String
    var tier: SkinTier
    var skinID: String?
}

/// A claimed quest, for the Completed list.
struct CompletedQuest: Identifiable, Codable, Hashable, Sendable {
    var questID: String
    var title: String
    var symbolName: String
    var xp: Int
    var claimedAt: Date

    var id: String { "\(questID)@\(claimedAt.timeIntervalSince1970)" }
}

/// Your standing: what `my_progress()` answers.
struct QuestProgress: Codable, Hashable, Sendable {
    var xp = 0
    var showBadge = true
    var questsDone = 0
    var weekStreak = 0
    var skins: [SkinReward] = []
    var recentClaims: [CompletedQuest] = []

    var level: LevelProgress { QuestLevels.progress(forXP: xp) }
    var badge: RankTier? { RankTier.forLevel(level.level) }
}

/// What a claim did, so the sheet knows whether to celebrate.
struct QuestClaim: Hashable, Sendable {
    var xpGained: Int
    var xp: Int
    var previousLevel: Int
    var level: Int
    var newSkins: [SkinReward]

    /// The badge tier this claim reached, if it crossed into a new one.
    var newTier: RankTier? {
        let tier = RankTier.forLevel(level)
        return tier != RankTier.forLevel(previousLevel) ? tier : nil
    }
}

/// Everything the Quests sheet shows.
struct QuestBoard: Hashable, Sendable {
    var quests: [Quest]
    var progress: QuestProgress
    /// True only when a server (or the mock standing in for one) grants XP.
    /// An older server without 028 gives a board the app counted itself,
    /// and nothing on it may promise a reward (App Review 2.1).
    var grantsRewards: Bool
    var syncedAt: Date

    /// The social quests 054 added ("social-x", "social-discord") are
    /// retired: Meadow's X and Discord are plain links in Settings, with no
    /// reward. A server that still lists them, or a past claim of one, is
    /// never shown.
    static func isRetired(_ questID: String) -> Bool { questID.hasPrefix("social-") }

    /// The quest as its row should promise it. A quest's skin slot is granted
    /// once: a weekly quest comes back every Monday, but after the first claim
    /// it pays XP only, so the row stops saying "Rare skin".
    func offering(_ quest: Quest) -> Quest {
        guard quest.skinTier != nil, progress.skins.contains(where: { $0.slot == "quest-\(quest.id)" }) else {
            return quest
        }
        var quest = quest
        quest.skinTier = nil
        return quest
    }

    func quests(_ cadence: QuestCadence) -> [Quest] { quests.filter { $0.cadence == cadence } }

    /// Finished and waiting for a tap: the green count on the trophy.
    var readyCount: Int { grantsRewards ? quests.filter { $0.state == .ready }.count : 0 }

    /// Nobody has earned anything yet: the sheet says "First steps".
    var isNewcomer: Bool { progress.xp == 0 && progress.questsDone == 0 }
}
