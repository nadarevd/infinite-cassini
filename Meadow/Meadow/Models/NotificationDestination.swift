import Foundation

/// Where tapping a notification goes. Pure, so the routing table is tested
/// rather than rediscovered by tapping.
enum NotificationDestination: Equatable {
    /// The post's own page, where its replies are.
    case post(Activity)
    /// The post has not been fetched yet; fetch it, then open it.
    case resolvePost(UUID)
    /// A seed, in the player.
    case seed(UUID)
    /// A person, for a follow.
    case profile(UUID)

    static func of(_ notification: MeadowNotification, post: Activity?) -> NotificationDestination? {
        switch notification.subject {
        case .you:
            return notification.actors.first.map { .profile($0.id) }
        case .seed(let id, _):
            return .seed(id)
        case .post(let id, _):
            guard let post else { return .resolvePost(id) }
            // A comment is read under its post, wherever that post came from.
            if notification.kind.isConversation { return .post(post) }
            // A planting's post *is* the seed; the player is its page.
            switch post.payload {
            case .planted(let seed), .collected(let seed): return .seed(seed.id)
            default: return .post(post.openTarget)
            }
        }
    }
}
