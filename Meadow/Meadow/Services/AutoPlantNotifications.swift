import Foundation
import UserNotifications

/// The background receipt for an auto-plant: a local notification with Undo
/// and Turn Off Auto-plant, folded into one per walk from the third plant.
enum AutoPlantNotifications {
    static let category = "meadow.autoplant"
    /// The folded walk notification. It has no Undo: it stands for several
    /// seeds, and an Undo that removed only one of them would be a lie.
    static let groupCategory = "meadow.autoplant.walk"
    static let groupID = "meadow.autoplant.walk"
    static let undoAction = "meadow.autoplant.undo"
    static let turnOffAction = "meadow.autoplant.off"
    static let seedKey = "seedID"
    static let titleKey = "title"
    static let artistKey = "artist"

    /// Registered once at launch. Neither action opens the app: Undo removes
    /// the seed in the background, and turning the feature off needs nothing
    /// on screen.
    static func registerCategories() {
        let undo = UNNotificationAction(identifier: undoAction, title: "Undo", options: [])
        let turnOff = UNNotificationAction(identifier: turnOffAction, title: "Turn Off Auto-plant", options: [])
        let center = UNUserNotificationCenter.current()
        center.setNotificationCategories([
            UNNotificationCategory(identifier: category, actions: [undo, turnOff], intentIdentifiers: []),
            UNNotificationCategory(identifier: groupCategory, actions: [turnOff], intentIdentifiers: [])
        ])
    }

    static func identifier(for seedID: UUID) -> String { "meadow.autoplant.\(seedID.uuidString)" }

    static func post(_ notice: AutoPlantReceipt.Notice, id: String, category: String,
                     userInfo: [String: String] = [:], silent: Bool = false) {
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.body
        content.categoryIdentifier = category
        content.threadIdentifier = groupID
        content.userInfo = userInfo
        if !silent { content.sound = .default }
        // No trigger: delivered now. Same id replaces the one already shown.
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    static func remove(ids: [String]) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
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

    /// In the foreground the toast already said it; a banner as well would
    /// say it twice. Other local notifications behave as they did before this
    /// delegate existed, which was to stay quiet while Meadow is open.
    /// A remote push has no toast behind it, so it shows: somebody liking your
    /// post is news while you are on the map too.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        // Onboarding's example notification is the one local notification
        // meant to be seen while Meadow is open: it shows what a push looks like.
        let isExample = notification.request.content.userInfo[NotificationService.exampleKey] != nil
        return notification.request.trigger is UNPushNotificationTrigger || isExample
            ? [.banner, .sound, .list] : []
    }
}
