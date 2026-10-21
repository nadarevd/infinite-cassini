#if DEBUG
import Foundation

/// The boards the Figma frames draw (Meadow/Quests), for the autopilot's
/// side-by-side screenshots. Level 23, 480 of 650 XP, as the frames have it.
enum QuestFixtures {
    static func board(_ frame: Autopilot.QuestsFrame, now: Date = .now) -> QuestBoard {
        switch frame {
        case .newcomer:
            return QuestBoard(quests: newcomerQuests, progress: QuestProgress(), grantsRewards: true, syncedAt: now,
                              social: SocialQuest.demo)
        case .done:
            var board = filled(now)
            board.progress.xp += 60
            board.quests = board.quests.map { quest in
                var quest = quest
                if quest.cadence == .daily { quest.claimedAt = now.addingTimeInterval(-600) }
                if quest.id == "collect-5" { quest.progress = 4 }
                return quest
            }.filter { !["like-5", "plant-3"].contains($0.id) }
            return board
        case .offline:
            var board = filled(now)
            board.syncedAt = Calendar.current.date(bySettingHour: 9, minute: 12, second: 0, of: now) ?? now
            return board
        default:
            return filled(now)
        }
    }

    /// Claimed in this open: Green Thumb keeps its place with a grey check.
    static let keptClaims: Set<String> = ["plant-3"]

    static func celebration(_ frame: Autopilot.QuestsFrame) -> QuestCelebration? {
        switch frame {
        // No skin: level 25's slot maps to polished chrome, a Meadow+ skin,
        // which must not be drawn as a free level reward (quest-rewards.md).
        case .levelUp: .levelUp(level: 25, xpToNext: 700, skins: [])
        case .tierUp: .tierUp(.sapling, level: 30)
        default: nil
        }
    }

    /// Wanderer's claim is the one that crossed the level in both frames.
    static func celebratedQuest(_ frame: Autopilot.QuestsFrame) -> Quest? {
        guard celebration(frame) != nil else { return nil }
        return quest("walk-2000", 2000, claimed: .now)
    }

    private static func filled(_ now: Date) -> QuestBoard {
        let progress = QuestProgress(xp: QuestLevels.totalXP(toReach: 23) + 480, questsDone: 41, weekStreak: 6,
                                     skins: [.init(slot: "level-12", tier: .rare),
                                             .init(slot: "quest-walk-2000", tier: .rare)],
                                     recentClaims: completed(now))
        return QuestBoard(quests: filledQuests(now), progress: progress, grantsRewards: true, syncedAt: now,
                          social: SocialQuest.demo)
    }

    private static func quest(_ id: String, _ progress: Int, claimed: Date? = nil) -> Quest {
        guard let definition = QuestFactory.definition(id) else { preconditionFailure("unknown fixture quest \(id)") }
        return definition.quest(progress: progress, claimedAt: claimed)
    }

    private static func filledQuests(_ now: Date) -> [Quest] {
        [quest("daily-collect", 1), quest("daily-walk", 320), quest("daily-plant", 0),
         quest("collect-5", 3), quest("walk-2000", 1400), quest("like-5", 5), quest("genres-3", 2),
         quest("plant-3", 3, claimed: now),
         quest("first-seed", 1, claimed: now.addingTimeInterval(-86_400 * 90)),
         quest("plant-25", 18), quest("collect-100", 64), quest("nbhd-10", 6)]
    }

    private static var newcomerQuests: [Quest] {
        [quest("first-seed", 0), quest("daily-collect", 0), quest("daily-walk", 0),
         quest("collect-5", 0), quest("plant-3", 0), quest("walk-2000", 0), quest("genres-3", 0), quest("like-5", 0),
         quest("plant-25", 0), quest("collect-100", 0), quest("walk-50k", 0), quest("nbhd-10", 0)]
    }

    private static func completed(_ now: Date) -> [CompletedQuest] {
        let titles = [("daily-collect", "Collect a seed", "basket"), ("daily-walk", "Walk 1 km", "figure.walk")]
        var claims = titles.enumerated().map { index, item in
            CompletedQuest(questID: item.0, title: item.1, symbolName: item.2, xp: 20,
                           claimedAt: now.addingTimeInterval(-86_400 * Double(index)))
        }
        claims += (2..<9).map {
            CompletedQuest(questID: "daily-like", title: "Like 2 seeds", symbolName: "heart", xp: 20,
                           claimedAt: now.addingTimeInterval(-86_400 * Double($0)))
        }
        return claims
    }
}
#endif
