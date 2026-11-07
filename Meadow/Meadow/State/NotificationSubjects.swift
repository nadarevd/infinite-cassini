import SwiftUI

/// The posts, songs and comments the inbox's rows are about, fetched in one
/// batch per page and kept for the session.
///
/// A notification carries an id and a short excerpt, which is nothing at all
/// for a photo or a shared song. Rather than widening the notification view
/// (a migration), this reads the same `activity_feed` and comment views the
/// feed already uses: two requests per page, never one per row. Until they
/// land, or if they fail, each row falls back to the payload's excerpt.
@MainActor
@Observable
final class NotificationSubjects {

    private(set) var posts: [UUID: Activity] = [:]
    /// Keyed by notification id: the comment a "commented" row quotes.
    private(set) var comments: [String: SeedComment] = [:]

    /// Ids already asked for, found or not, so scrolling back does not refetch
    /// a deleted post on every appearance.
    @ObservationIgnored private var requested: Set<UUID> = []
    @ObservationIgnored unowned let backend: MeadowBackend

    init(backend: MeadowBackend) {
        self.backend = backend
    }

    func preview(for notification: MeadowNotification) -> NotificationPreview {
        let post = notification.subject.wireID.flatMap { posts[$0] }
        return NotificationPreview.make(for: notification, post: post,
                                        comment: comments[notification.id])
    }

    func clear() {
        posts = [:]
        comments = [:]
        requested = []
    }

    /// Resolves whatever in `items` has not been resolved yet.
    func load(for items: [MeadowNotification]) async {
        let ids = Array(Set(items.compactMap(\.subject.wireID)).subtracting(requested))
        let commented = items.filter { $0.kind.isConversation && comments[$0.id] == nil }
        let commentPosts = Array(Set(commented.compactMap(\.subject.postID)))
        guard !ids.isEmpty || !commentPosts.isEmpty else { return }

        // Marked only on success, so a request lost to the network is retried
        // on the next refresh rather than leaving the rows bare for good.
        if !ids.isEmpty, let fetched = try? await backend.activities(ids: ids) {
            requested.formUnion(ids)
            for post in fetched { posts[post.id] = post }
        }
        let pool = commentPosts.isEmpty ? []
            : (try? await backend.recentComments(on: commentPosts, limit: commentPosts.count * 10)) ?? []
        for notification in commented {
            if let match = Self.comment(for: notification, in: pool) {
                comments[notification.id] = match
            }
        }
    }

    /// The comment a "commented on" row should quote: the newest one under the
    /// post by the newest person the row names. Falls back to the newest by
    /// anyone it names, so a row never quotes a stranger it did not mention.
    nonisolated static func comment(for notification: MeadowNotification,
                                    in pool: [SeedComment]) -> SeedComment? {
        guard notification.kind.isConversation, let postID = notification.subject.postID else { return nil }
        let named = notification.actors.map(\.id)
        let onPost = pool.filter { $0.seedID == postID && named.contains($0.authorID) }
            .sorted { $0.createdAt > $1.createdAt }
        if let lead = named.first, let theirs = onPost.first(where: { $0.authorID == lead }) {
            return theirs
        }
        return onPost.first
    }
}
