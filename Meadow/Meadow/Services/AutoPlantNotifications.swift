import Foundation
import UserNotifications

/// The auto-plant day overview: one local notification at 9:00 pm on a day
/// with an auto-plant, rescheduled with the new count after each plant. There
/// is no per-plant notification, so a long walk never pings more than once.
enum AutoPlantNotifications {
    static let category = "meadow.autoplant"
    static let groupID = "meadow.autoplant"
    static let turnOffAction = "meadow.autoplant.off"
    private static let storeKey = "autoPlant.dayOverview"

    /// Registered once at launch. Turning the feature off needs nothing on
    /// screen, so the action does not open the app.
    static func registerCategories() {
        let turnOff = UNNotificationAction(identifier: turnOffAction, title: "Turn Off Auto-plant", options: [])
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: category, actions: [turnOff], intentIdentifiers: [])
        ])
    }

    /// Survives relaunch and a background kill, so the count is not lost.
    static func stored(_ defaults: UserDefaults = .standard) -> AutoPlantDayOverview? {
        defaults.data(forKey: storeKey).flatMap { try? JSONDecoder().decode(AutoPlantDayOverview.self, from: $0) }
    }

    private static func save(_ overview: AutoPlantDayOverview?, _ defaults: UserDefaults) {
        defaults.set(overview.flatMap { try? JSONEncoder().encode($0) }, forKey: storeKey)
    }

    /// Counts a plant and schedules (or replaces) tonight's summary.
    static func recordPlant(seedID: UUID?, title: String, now: Date = .now,
                            calendar: Calendar = .current, defaults: UserDefaults = .standard) {
        let previous = stored(defaults)
        let overview = AutoPlantDayOverview.recording(.init(seedID: seedID, title: title),
                                                      to: previous, now: now, calendar: calendar)
        // A time zone change can move the day's id; the old request must not
        // also fire.
        if let previous, previous.identifier(calendar: calendar) != overview.identifier(calendar: calendar) {
            removePendingOverviews()
        }
        save(overview, defaults)
        schedule(overview, calendar: calendar)
    }

    /// An undone plant lowers the count; at zero the pending summary goes.
    static func recordUndo(seedID: UUID, now: Date = .now,
                           calendar: Calendar = .current, defaults: UserDefaults = .standard) {
        guard let previous = stored(defaults), previous.fireDate > now else { return }
        let overview = previous.removing(seedID: seedID)
        guard overview != previous else { return }
        if overview.count == 0 {
            save(nil, defaults)
            removePendingOverviews()
        } else {
            save(overview, defaults)
            schedule(overview, calendar: calendar)
        }
    }

    /// Forgets the day's count and its pending summary: the account that
    /// planted these songs has signed out or been deleted.
    static func reset(calendar: Calendar = .current, defaults: UserDefaults = .standard) {
        removePendingOverviews()
        save(nil, defaults)
    }

    /// Every pending day-overview request, found by prefix rather than by an
    /// id recomputed from the stored date: after a big time zone change the
    /// current calendar names a different day than the one scheduled.
    private static func removePendingOverviews() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter(isOverview)
            if !ids.isEmpty { center.removePendingNotificationRequests(withIdentifiers: ids) }
        }
    }

    /// True for the day-overview request, which is meant to be seen.
    static func isOverview(_ id: String) -> Bool { id.hasPrefix("meadow.autoplant.day.") }

    /// A pending request with the same id is replaced, and replacing one
    /// does not alert: only the delivery at 9:00 pm does.
    private static func schedule(_ overview: AutoPlantDayOverview, calendar: Calendar) {
        guard let notice = overview.notice else { return }
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        content.categoryIdentifier = category
        content.threadIdentifier = groupID
        content.sound = .default
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: overview.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: overview.identifier(calendar: calendar), content: content, trigger: trigger))
    }
}

/// Hands notification actions, and taps on remote pushes, to the app. Set as the delegate in
/// `AppModel.init`, so an action that launches Meadow in the background
/// finds it listening before any view exists.
final class NotificationResponder: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    /// What the app does with an action, given the action id and the
    /// notification's strings. Set once, on the main actor.
    var handle: (@MainActor @Sendable (String, [String: String]) async -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        let info = response.notification.request.content.userInfo
            .reduce(into: [String: String]()) { result, pair in
                if let key = pair.key as? String, let value = pair.value as? String { result[key] = value }
            }
        guard let handle else { return }
        await handle(action, info)
    }

    /// The 9 pm day overview shows even with Meadow open: it summarises the
    /// day, and the toasts only said each plant. Other local notifications
    /// stay quiet while Meadow is open, as before this delegate existed.
    /// A remote push has no toast behind it, so it shows: somebody liking your
    /// post is news while you are on the map too.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        // Onboarding's example notification is the one local notification
        // meant to be seen while Meadow is open: it shows what a push looks like.
        let isExample = notification.request.content.userInfo[NotificationService.exampleKey] != nil
        if AutoPlantNotifications.isOverview(notification.request.identifier) { return [.banner, .list, .sound] }
        return notification.request.trigger is UNPushNotificationTrigger || isExample
            ? [.banner, .sound, .list] : []
    }
}
