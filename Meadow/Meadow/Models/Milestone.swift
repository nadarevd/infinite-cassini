import Foundation

/// When a like or a comment is worth telling someone about.
///
/// Every like used to file a notification, which is fine at three and noise at
/// forty. The rule is now a short ladder of counts: the first few are each
/// news, after that only the round numbers are.
///
/// The server applies the same ladder in `meadow_on_activity_reaction`
/// (`docs/sql/004_milestones.sql`), and that is the copy that actually decides
/// what reaches the inbox. This one drives the mock and the local stand-in.
/// If one moves, move both — `Tests/MilestoneChecks.swift` pins the list.
enum Milestone {
    /// The counts that notify. Ascending, and the check script relies on it.
    static let thresholds = [1, 2, 3, 5, 10, 20, 50, 100, 250]

    enum Reaction {
        case like
        case comment

        fileprivate func noun(_ count: Int) -> String {
            switch self {
            case .like:    return count == 1 ? "like" : "likes"
            case .comment: return count == 1 ? "comment" : "comments"
            }
        }
    }

    /// True when a reaction bringing the total to `count` should notify.
    /// Counts past the top of the ladder stay quiet: 250 is the last word.
    static func shouldNotify(count: Int) -> Bool {
        thresholds.contains(count)
    }

    /// The headline for a milestone, or nil when `count` isn't one — so a
    /// caller cannot word a notification the rule would not have sent.
    static func title(for reaction: Reaction, count: Int) -> String? {
        guard shouldNotify(count: count) else { return nil }
        switch (reaction, count) {
        case (.like, 20):
            return "Your seed is picking up traction 🌱 (20 likes)"
        case (.comment, 20):
            return "Your seed has people talking 💬 (20 comments)"
        case (_, 50...):
            return "Your seed hit \(count) \(reaction.noun(count))"
        case (.like, 1):
            return "Someone liked your seed ❤️"
        case (.comment, 1):
            return "Someone commented on your seed 💬"
        default:
            return "Your seed has \(count) \(reaction.noun(count))"
        }
    }
}
