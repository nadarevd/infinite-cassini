import Foundation

/// Pokemon-Go-style weekly quest. Progress is evaluated against live app
/// state; quests reset every week (Monday 00:00 local).
struct Quest: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var detail: String
    var symbolName: String
    var target: Int
    var progress: Int = 0
    var reward: String

    var isComplete: Bool { progress >= target }
    var fraction: Double { target == 0 ? 0 : min(1, Double(progress) / Double(target)) }
}

enum QuestFactory {
    /// Nothing grants a quest's reward yet, so no screen may name one: an app
    /// that promises a prize it never gives fails App Review (Guideline 2.1)
    /// and disappoints the people who earn it. Flip this when rewards exist.
    static let rewardsAreGranted = false

    /// The current quest week's start (Monday 00:00 local time).
    /// Monday 00:00 UTC: the same instant for everybody, and the one the
    /// server's `meadow_week_start()` uses to count plantings. A local Monday
    /// would let the app and the server disagree for a day either side.
    static var currentWeekStart: Date {
        let calendar = utcWeeks
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: .now)
        return calendar.date(from: components) ?? .now
    }

    static var nextResetDate: Date {
        utcWeeks.date(byAdding: .weekOfYear, value: 1, to: currentWeekStart) ?? currentWeekStart
    }

    /// ISO weeks (Monday first) in UTC.
    private static let utcWeeks: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .gmt
        return calendar
    }()

    /// This week's quest board. Deterministic per week so everyone sees the
    /// same board — server-driven quests can replace this later.
    static func weeklyQuests() -> [Quest] {
        [
            Quest(id: "collect-5", title: "Forager",
                  detail: "Collect 5 seeds this week",
                  symbolName: "basket.fill", target: 5,
                  reward: "Neon marker skin (7 days)"),
            Quest(id: "plant-3", title: "Green Thumb",
                  detail: "Plant 3 seeds this week",
                  symbolName: "leaf.circle.fill", target: 3,
                  reward: "+1 bonus drop this week"),
            Quest(id: "walk-2000", title: "Wanderer",
                  detail: "Walk 2 km with Meadow open",
                  symbolName: "figure.walk", target: 2000,
                  reward: "Gold marker skin (7 days)"),
            Quest(id: "genres-3", title: "Eclectic Ears",
                  detail: "Collect seeds from 3 different genres",
                  symbolName: "music.note.list", target: 3,
                  reward: "Profile badge"),
            Quest(id: "like-5", title: "Good Neighbour",
                  detail: "Like 5 seeds from other planters",
                  symbolName: "heart.fill", target: 5,
                  reward: "Profile badge"),
        ]
    }
}
