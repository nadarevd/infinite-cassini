import Foundation

/// A one-time quest that completes when you open one of Meadow's community
/// pages from the app (054: "Visit Meadow on X", "Visit the Meadow Discord").
///
/// App Review 3.2.2 and X's rules: the reward is for opening the link, never
/// for following or joining. Nothing here asks for either or checks it.
/// The link comes from the server; a quest without one is never sent.
struct SocialQuest: Identifiable, Hashable, Sendable {
    let id: String
    var title: String
    var detail: String
    var symbolName: String
    var url: URL
    var xp: Int
    var claimedAt: Date?

    var isDone: Bool { claimedAt != nil }

    /// Only Meadow's own pages, the hosts 054's check allows. A link from
    /// anywhere else is dropped, so a bad catalogue row hides the quest
    /// instead of opening something unexpected.
    static let allowedHosts: Set<String> = ["x.com", "discord.gg", "discord.com"]

    static func isAllowed(_ url: URL) -> Bool {
        url.scheme == "https" && url.query == nil && SocialQuest.allowedHosts.contains(url.host() ?? "")
    }

    /// The art in the row: a bird for X, chat bubbles for Discord. Stylised,
    /// not either platform's logo.
    var art: QuestMissionFamily { QuestMissionFamily(questID: id) }

    /// The demo world's pair, as 054 seeds them (with a placeholder invite,
    /// so both rows can be walked through).
    static let demo: [SocialQuest] = [
        SocialQuest(id: "social-x", title: "Visit Meadow on X", detail: "Opens Meadow's page on X",
                    symbolName: "bubble.left", url: URL(string: "https://x.com/themeadowapp")!, xp: 10),
        SocialQuest(id: "social-discord", title: "Visit the Meadow Discord", detail: "Opens the Meadow Discord",
                    symbolName: "bubble.left.and.bubble.right", url: URL(string: "https://discord.gg/meadow")!, xp: 10)
    ]
}
