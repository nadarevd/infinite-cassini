import Foundation
import UserNotifications

/// Auto-plant's receipts: a toast with Undo in the app, and one day-overview
/// notification at 9 pm.
extension AppModel {

    /// Every auto-plant counts toward tonight's one day-overview notification
    /// (see `AutoPlantDayOverview`); none posts its own. In the app the toast
    /// still announces it, with Undo.
    func announceAutoPlant(_ planted: AutoPlanter.Planted) {
        AutoPlantNotifications.recordPlant(seedID: planted.seedID, title: planted.title)
        guard !planted.inBackground else { return }
        toasts.show(AutoPlantReceipt.toastText(title: planted.title), symbol: "leaf.fill",
                    action: .init(title: "Undo") { [weak self] in
                        Task { await self?.undoFromToast(planted) }
                    })
    }

    private func undoFromToast(_ planted: AutoPlanter.Planted) async {
        guard await undoAutoPlant(planted) else { return }
        toasts.show(AutoPlantReceipt.undoneText, symbol: "arrow.uturn.backward")
    }

    /// Called from `init`, before any view exists, so an action that wakes
    /// Meadow in the background is heard.
    func wireAutoPlantNotifications() {
        AutoPlantNotifications.registerCategories()
        UNUserNotificationCenter.current().delegate = notificationResponder
        notificationResponder.handle = { [weak self] action, info in
            await self?.handleNotificationAction(action, info: info)
        }
    }

    private func handleNotificationAction(_ action: String, info: [String: String]) async {
        switch action {
        case AutoPlantNotifications.turnOffAction:
            settings.autoPlant = false
        case UNNotificationDefaultActionIdentifier:
            // A remote push opens what it is about; anything else (a local
            // receipt or milestone) only asks for Meadow to open.
            guard let notification = RemotePush.notification(from: info) else { return }
            await openRemoteNotification(notification)
        default:
            break
        }
    }
}
