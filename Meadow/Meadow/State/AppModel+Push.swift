import Foundation
import UIKit
import UserNotifications

/// Remote push: keeping this phone's token on the server while the account is
/// signed in and notifications are on, and opening what a tapped push is about.
extension AppModel {

    /// Asks APNs for a token whenever the app may notify: at launch, after
    /// signing in, and when permission is granted. APNs answers through
    /// `MeadowAppDelegate`, every time, so a token that changed (a restore
    /// onto a new phone) reaches the server on the next launch.
    func refreshPushRegistration() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        let allowed = status == .authorized || status == .provisional || status == .ephemeral
        guard allowed, settings.notificationsEnabled else {
            // Turned off in Settings (Meadow's or the system's): stop pushing
            // here rather than sending what iOS will hide anyway.
            await unregisterPushToken()
            return
        }
        UIApplication.shared.registerForRemoteNotifications()
    }

    func didReceiveDeviceToken(_ data: Data) {
        let token = RemotePush.hex(data)
        pushToken = token
        guard !needsAuthentication, settings.notificationsEnabled else { return }
        // APNs answers every registration, and the app now asks each time it
        // comes forward; the same token within a day is already on the server.
        if let last = pushTokenUploaded, last.token == token,
           Date.now.timeIntervalSince(last.at) < 24 * 60 * 60 { return }
        Task {
            // No toast: nobody asked for this, and the next foreground tries again.
            do {
                try await backend.registerDeviceToken(token, environment: RemotePush.current)
                pushTokenUploaded = (token, .now)
            } catch {
                #if DEBUG
                print("[push] token upload failed: \(error)")
                #endif
            }
        }
    }

    /// Before signing out, while the session can still say whose token it is.
    func unregisterPushToken() async {
        guard let pushToken, !needsAuthentication else { return }
        pushTokenUploaded = nil
        do {
            try await backend.unregisterDeviceToken(pushToken)
        } catch {
            // The server drops it on its own the first time APNs calls it dead,
            // or moves it when the next person signs in on this phone.
            #if DEBUG
            print("[push] token removal failed: \(error)")
            #endif
        }
    }

    /// Somebody's profile as a full page, from a sheet that was showing it
    /// (`EnvironmentValues.openFullProfile`): on the Feed's stack, where a
    /// profile from a post or a push opens. The caller closes its sheet.
    func openFullProfile(_ id: UUID) {
        seedPlayer.collapseToPill()
        selectedTab = .feed
        pushDestination = .profile(id)
    }

    /// A tapped push. Routed by the same table as a tapped inbox row; a post
    /// and a profile open on the Feed, whose stack is where the inbox opens
    /// them too, and a seed opens in the player.
    func openRemoteNotification(_ notification: MeadowNotification) async {
        // A push can launch Meadow cold, before the session is restored.
        if needsAuthentication { await auth?.restore() }
        guard !needsAuthentication else { return }
        Task { await notifications.refreshUnreadCount() }

        var destination = NotificationDestination.of(notification, post: nil)
        if case .resolvePost(let id) = destination {
            guard let post = try? await backend.activities(ids: [id]).first else {
                toasts.show("That post is gone now.", symbol: "clock.badge.xmark")
                return
            }
            destination = NotificationDestination.of(notification, post: post)
        }
        switch destination {
        case .seed(let id):
            openSeed(id)
        case .post, .profile:
            selectedTab = .feed
            pushDestination = destination
        case .resolvePost, nil:
            break
        }
    }
}
