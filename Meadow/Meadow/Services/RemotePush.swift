import Foundation
import UIKit

/// Remote push: the inbox, delivered to the lock screen.
///
/// The server files a notification the way it always has (005), and a sender
/// next to it pushes the same row to every phone registered for the account
/// (032, `auth/src/push.js`). The pure parts live here so they are tested
/// rather than rediscovered on a device: the token's spelling, which APNs it
/// belongs to, and what a tapped push is about.
enum RemotePush {
    /// Which APNs a token is valid on. A debug build is signed with the
    /// development `aps-environment` and gets sandbox tokens; TestFlight and the
    /// App Store get production ones, and a token sent to the other host fails
    /// with BadDeviceToken.
    enum Environment: String, Equatable {
        case sandbox, production
    }

    static func environment(isDebug: Bool) -> Environment {
        isDebug ? .sandbox : .production
    }

    static var current: Environment {
        #if DEBUG
        environment(isDebug: true)
        #else
        environment(isDebug: false)
        #endif
    }

    /// APNs hands over raw bytes; the server stores and sends lowercase hex.
    static func hex(_ token: Data) -> String {
        token.map { String(format: "%02x", $0) }.joined()
    }

    /// The inbox row a push is about, from the payload's custom keys (the
    /// server sends the row's own columns as strings). Nil for anything that
    /// is not a Meadow push, such as auto-plant's local receipts.
    static func notification(from info: [String: String]) -> MeadowNotification? {
        guard let key = info["kind"], let kind = MeadowNotification.Kind(key: key),
              let wireKind = info["subject_kind"],
              let subject = MeadowNotification.Subject(wireKind: wireKind,
                                                        id: info["subject_id"].flatMap(UUID.init(uuidString:)),
                                                        title: info["subject_title"])
        else { return nil }
        // Only the newest actor: enough to open a follower's profile, which is
        // the one destination that needs a person.
        let actor = info["actor_id"].flatMap(UUID.init(uuidString:)).map {
            ActivityActor(id: $0, displayName: info["actor_name"] ?? "", handle: "")
        }
        return MeadowNotification(kind: kind, subject: subject, actors: actor.map { [$0] } ?? [],
                                  actorCount: actor == nil ? 0 : 1, lastEventAt: .now)
    }
}

/// Receives the device token, which only an application delegate is told.
///
/// The token can arrive before `MeadowApp` has handed over its model (a
/// registration from a previous launch answers early), so it is kept until
/// someone is listening.
final class MeadowAppDelegate: NSObject, UIApplicationDelegate {
    var onDeviceToken: ((Data) -> Void)? {
        didSet {
            guard let onDeviceToken, let pendingToken else { return }
            self.pendingToken = nil
            onDeviceToken(pendingToken)
        }
    }
    private var pendingToken: Data?

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        if let onDeviceToken { onDeviceToken(deviceToken) } else { pendingToken = deviceToken }
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Nothing a person can do about it; the next launch asks again.
        #if DEBUG
        print("[push] registration failed: \(error.localizedDescription)")
        #endif
    }
}
