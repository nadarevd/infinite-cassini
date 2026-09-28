import Foundation
import UserNotifications

/// Local notifications for seed pickups, milestones and quest completion.
/// Push notifications (APNs) need a paid developer account + a server —
/// this local pipeline is structured so swapping in remote pushes later only
/// changes the delivery mechanism, not the call sites.
enum NotificationService {

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func notify(title: String, body: String, delay: TimeInterval = 1) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, delay), repeats: false))
        UNUserNotificationCenter.current().add(request)
    }

    static func notifySeedPickedUp(_ message: String) {
        notify(title: "Your seed was picked up! 🌱", body: message)
    }

    /// A like or comment total reaching a rung of `Milestone.thresholds`.
    /// Returns without a sound between rungs, so a caller can report every
    /// reaction and let the ladder decide — the same rule the server applies
    /// in `docs/sql/004_milestones.sql`.
    static func notifyReactionMilestone(_ reaction: Milestone.Reaction, count: Int, trackTitle: String) {
        guard let title = Milestone.title(for: reaction, count: count) else { return }
        notify(title: title, body: "“\(trackTitle)”")
    }

    static func notifyQuestComplete(_ quest: Quest) {
        let body = QuestFactory.rewardsAreGranted ? "\(quest.detail) — reward: \(quest.reward)" : quest.detail
        notify(title: "Quest complete: \(quest.title) 🏆", body: body)
    }
}
