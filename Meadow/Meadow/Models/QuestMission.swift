import Foundation

/// The art a quest wears (Figma `Quest/Mission Art`, Meadow/Components): one
/// image per kind of quest, whatever its cadence or target. The kind is the
/// quest's metric, looked up once in `byMetric`, so a new quest picks up its
/// art from its metric alone.
enum QuestMissionFamily: String, CaseIterable, Sendable {
    case walk, plant, collect, like, listen, explore
    case cleanSweep = "clean-sweep"
    /// The social quests (054): a stylised bird and chat bubbles, never a
    /// platform's logo. Chosen by `SocialQuest.art`, not by a metric.
    case bird, chat

    static let byMetric: [QuestMetric: QuestMissionFamily] = [
        .walkMeters: .walk,
        .plants: .plant,
        .collected: .collect,
        .likes: .like,
        .genres: .listen,
        .neighbourhoods: .explore,
        .weeklyDone: .cleanSweep
    ]

    /// A metric the app does not know yet (a newer server) gets the sprout,
    /// Meadow's most general picture, rather than another quest's art.
    static let fallback: QuestMissionFamily = .plant

    init(metric: QuestMetric?) {
        self = metric.flatMap { Self.byMetric[$0] } ?? Self.fallback
    }

    /// The server's `metric` text, as 028 names it.
    init(metricName: String) {
        self.init(metric: QuestMetric(rawValue: metricName))
    }

    /// The board RPC sends no metric; the definitions are mirrored by ID
    /// (`QuestRules.swift`), so the ID finds it.
    init(questID: String) {
        switch questID {
        case "social-x": self = .bird
        case "social-discord": self = .chat
        default: self.init(metric: QuestFactory.definition(questID)?.metric)
        }
    }

    /// The vector asset: `QuestMission/<family>-row` (32 pt, in the progress
    /// ring) or `-detail` (96 pt, in the claim celebration).
    func assetName(detail: Bool) -> String {
        "QuestMission/\(rawValue)-\(detail ? "detail" : "row")"
    }
}
