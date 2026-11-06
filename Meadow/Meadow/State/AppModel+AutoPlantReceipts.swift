import Foundation
import UserNotifications

/// Auto-plant's receipts: every plant is announced with an Undo, as a toast
/// in the app and as a notification outside it.
extension AppModel {

    func announceAutoPlant(_ planted: AutoPlanter.Planted) {
        if planted.inBackground {
            notifyBackgroundPlant(planted)
        } else {
            toasts.show(AutoPlantReceipt.toastText(title: planted.title), symbol: "leaf.fill",
                        action: .init(title: "Undo") { [weak self] in
                            Task { await self?.undoFromToast(planted) }
                        })
        }
    }

    private func undoFromToast(_ planted: AutoPlanter.Planted) async {
        guard await undoAutoPlant(planted) else { return }
        toasts.show(AutoPlantReceipt.undoneText, symbol: "arrow.uturn.backward")
    }

    /// One notification per plant, until the third plant of a walk folds
    /// them into one.
    private func notifyBackgroundPlant(_ planted: AutoPlanter.Planted) {
        guard let seedID = planted.seedID else { return }
        let walk = autoPlanter.recordBackgroundPlant(planted, walk: collectSession.startedAt ?? location.backgroundSince)
        if let grouped = AutoPlantReceipt.groupedNotice(titles: walk.map(\.title)) {
            AutoPlantNotifications.remove(ids: walk.compactMap(\.seedID).map(AutoPlantNotifications.identifier))
            AutoPlantNotifications.post(grouped, id: AutoPlantNotifications.groupID,
                                        category: AutoPlantNotifications.groupCategory)
            return
        }
        let notice = AutoPlantReceipt.notice(title: planted.title, artist: planted.artist,
                                             place: placeChain.first?.name)
        AutoPlantNotifications.post(notice, id: AutoPlantNotifications.identifier(for: seedID),
                                    category: AutoPlantNotifications.category,
                                    userInfo: [AutoPlantNotifications.seedKey: seedID.uuidString,
                                               AutoPlantNotifications.titleKey: planted.title,
                                               AutoPlantNotifications.artistKey: planted.artist])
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
        case AutoPlantNotifications.undoAction:
            guard let id = info[AutoPlantNotifications.seedKey].flatMap(UUID.init(uuidString:)) else { return }
            // A background launch has not restored the session yet.
            if needsAuthentication { await auth?.restore() }
            let title = info[AutoPlantNotifications.titleKey] ?? ""
            let planted = AutoPlanter.Planted(seedID: id, title: title,
                                              artist: info[AutoPlantNotifications.artistKey] ?? "",
                                              inBackground: true)
            guard await undoAutoPlant(planted) else { return }
            autoPlanter.forgetWalkPlant(seedID: id)
            // Replaces the receipt, quietly, so the lock screen says it worked.
            AutoPlantNotifications.post(AutoPlantReceipt.undoneNotice(title: title),
                                        id: AutoPlantNotifications.identifier(for: id),
                                        category: "", silent: true)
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
