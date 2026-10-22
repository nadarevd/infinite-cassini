import Foundation

/// Something that happened to a post, announced to every list that holds it.
///
/// The same post sits, by value, in the feed, up to four profile lanes, a
/// search and an open thread. Each of those used to keep whatever it last
/// fetched, so a post you had just written was missing from your own profile
/// until you pulled to refresh or switched tabs. Now `PostActions` announces
/// each change once and every list folds it in with `PostTimeline.apply`,
/// the same way `ActivityReactionChange` already does for likes and reposts.
///
/// Optimistic changes are announced too, and so are their rollbacks: a
/// pending post appears with `.created`, and is then either `.confirmed`
/// (replaced by the server's row) or `.removed` (it failed to send).
enum PostChange: Sendable {
    /// A post appeared. `placeIDs` is the room chain it was written in, so a
    /// feed scoped to another room leaves it out; nil when unknown.
    case created(Activity, placeIDs: [String]?)
    /// The server's row for a pending post, which carries the real id.
    case confirmed(pendingID: UUID, Activity, placeIDs: [String]?)
    /// Gone: deleted, removed by its failed send, or put back from a failed
    /// delete (`.created` again, with no room known).
    case removed(Activity)
    /// `authorID` pinned `post` to their profile, or unpinned with nil.
    case pinned(authorID: UUID, post: Activity?)
    /// A pin write failed and what was pinned before is not known here: the
    /// author's lanes ask the server again.
    case stale(authorID: UUID)
    /// A reply was written; the activity is the reply as a lane row
    /// (`.reply(text, parent)`). `.unreplied` takes it back.
    case replied(Activity)
    case unreplied(Activity)

    static let key = "postChange"

    func post() {
        NotificationCenter.default.post(name: .meadowPostDidChange, object: nil,
                                        userInfo: [Self.key: self])
    }

    static func from(_ note: Notification) -> PostChange? {
        note.userInfo?[key] as? PostChange
    }

    /// How this moves `userID`'s post count on their profile header. The
    /// count is what the server's `postCount` returns: everything they put
    /// on the feed themselves, not reposts.
    func postCountDelta(for userID: UUID) -> Int {
        switch self {
        case .created(let post, _):
            return post.actor.id == userID && post.repostedBy == nil ? 1 : 0
        case .removed(let post):
            return post.actor.id == userID && post.repostedBy == nil ? -1 : 0
        case .confirmed, .pinned, .stale, .replied, .unreplied:
            return 0
        }
    }
}

extension Notification.Name {
    /// Posted with a `PostChange`. See there.
    static let meadowPostDidChange = Notification.Name("meadow.postDidChange")
}

/// Which list a `PostChange` is being folded into, because a change means
/// different things to each: a new post goes to the top of the feed and of
/// its author's Posts tab, and nowhere else.
enum TimelineScope: Equatable, Sendable {
    /// The feed. `place` is the room it is scoped to; nil means everyone.
    case feed(FeedScope, place: Place?)
    /// One lane of one person's profile.
    case lane(userID: UUID, ActivityLane)
    /// A search result list: only edits and removals apply.
    case search
}

/// The rules for folding a `PostChange` into a list. Pure, so every case is
/// tested without a view (`PostTimelineTests`).
enum PostTimeline {
    /// - Parameter reachedEnd: the list holds everything older too, so an
    ///   unpinned post can go back to its place even if that is the bottom.
    static func apply(_ change: PostChange, to items: inout [Activity],
                      in scope: TimelineScope, reachedEnd: Bool = false) {
        switch change {
        case .created(let post, let placeIDs):
            guard accepts(post, placeIDs: placeIDs, in: scope),
                  !items.contains(where: { $0.timelineID == post.timelineID }) else { return }
            insert(post, into: &items, scope: scope)
        case .confirmed(let pendingID, let post, let placeIDs):
            confirm(pendingID, with: post, placeIDs: placeIDs, items: &items, scope: scope)
        case .removed(let post):
            items.removeAll { $0.id == post.id || $0.replyParentID == post.id }
        case .pinned(let authorID, let post):
            pin(post, by: authorID, items: &items, scope: scope, reachedEnd: reachedEnd)
        case .stale:
            return
        case .replied(let reply):
            applyReply(reply, delta: 1, items: &items, scope: scope)
        case .unreplied(let reply):
            applyReply(reply, delta: -1, items: &items, scope: scope)
        }
    }

    /// Whether the lists of `scope` must ask the server again.
    static func needsReload(after change: PostChange, in scope: TimelineScope) -> Bool {
        guard case .stale(let authorID) = change, case .lane(let userID, .posts) = scope else { return false }
        return authorID == userID
    }

    // MARK: - Rules

    private static func accepts(_ post: Activity, placeIDs: [String]?, in scope: TimelineScope) -> Bool {
        switch scope {
        case .feed(let feedScope, let place):
            // The Feed carries written posts only (055).
            guard post.isFeedPost else { return false }
            // Following always includes your own posts; a room only what was
            // written in it, and an unknown room only the unscoped feed.
            guard feedScope == .place, let place else { return true }
            return placeIDs?.contains(place.id) ?? false
        case .lane(let userID, let lane):
            return lane == .posts && post.actor.id == userID
        case .search:
            return false
        }
    }

    private static func confirm(_ pendingID: UUID, with post: Activity, placeIDs: [String]?,
                                items: inout [Activity], scope: TimelineScope) {
        guard let index = items.firstIndex(where: { $0.id == pendingID }) else {
            // Not here: this list loaded after the pending row went out, from
            // a server that did not have the post yet. It belongs here now.
            apply(.created(post, placeIDs: placeIDs), to: &items, in: scope)
            return
        }
        if items.contains(where: { $0.timelineID == post.timelineID }) {
            items.remove(at: index)
        } else {
            items[index] = post
        }
    }

    /// Newest first by `pageDate`, below a pinned post at the top of a Posts
    /// lane. A pinned post itself goes back to the top.
    private static func insert(_ post: Activity, into items: inout [Activity], scope: TimelineScope) {
        if case .lane(_, .posts) = scope, post.isPinned, post.repostedBy == nil {
            items.insert(post, at: 0)
            return
        }
        let start = hasPinnedTop(items, scope: scope) ? 1 : 0
        let index = items[start...].firstIndex { $0.pageDate <= post.pageDate } ?? items.endIndex
        items.insert(post, at: index)
    }

    private static func hasPinnedTop(_ items: [Activity], scope: TimelineScope) -> Bool {
        guard case .lane(_, .posts) = scope, let first = items.first else { return false }
        return first.isPinned && first.repostedBy == nil
    }

    /// One pinned post per person. Every copy of their posts learns which one
    /// it is; on their Posts lane the pinned one moves to the top and the one
    /// it replaces goes back to where it was written.
    private static func pin(_ post: Activity?, by authorID: UUID, items: inout [Activity],
                            scope: TimelineScope, reachedEnd: Bool) {
        let previousTop = hasPinnedTop(items, scope: scope) ? items.first : nil
        for index in items.indices where items[index].actor.id == authorID {
            items[index].isPinned = items[index].id == post?.id
        }
        guard case .lane(let userID, .posts) = scope, userID == authorID else { return }

        if let previousTop, previousTop.id != post?.id {
            items.removeFirst()
            var unpinned = previousTop
            unpinned.isPinned = false
            // Back in its place only if that place is among what is loaded;
            // otherwise the next page brings it.
            if reachedEnd || items.last.map({ unpinned.pageDate >= $0.pageDate }) ?? true {
                insert(unpinned, into: &items, scope: scope)
            }
        }
        guard var post, previousTop?.id != post.id else { return }
        items.removeAll { $0.id == post.id && $0.repostedBy == nil }
        post.isPinned = true
        post.repostedBy = nil
        post.repostedAt = nil
        items.insert(post, at: 0)
    }

    private static func applyReply(_ reply: Activity, delta: Int, items: inout [Activity], scope: TimelineScope) {
        guard let parentID = reply.replyParentID else { return }
        for index in items.indices where items[index].id == parentID {
            items[index].counts.comments = max(0, items[index].counts.comments + delta)
        }
        guard case .lane(let userID, .replies) = scope, reply.actor.id == userID else { return }
        if delta > 0 {
            guard !items.contains(where: { $0.id == reply.id }) else { return }
            insert(reply, into: &items, scope: scope)
        } else {
            items.removeAll { $0.id == reply.id }
        }
    }

    /// The first page of a Posts lane: the pinned post on top, and not again
    /// further down. Both backends build the wall this way.
    static func wallPage(pinned: Activity?, merged: [Activity], limit: Int) -> [Activity] {
        guard var pinned else { return Array(merged.prefix(limit)) }
        pinned.isPinned = true
        pinned.repostedBy = nil
        pinned.repostedAt = nil
        let rest = merged.filter { !($0.id == pinned.id && $0.repostedBy == nil) }
        return [pinned] + rest.prefix(limit)
    }
}

extension Activity {
    /// The post a reply row answers, if this is a reply row.
    var replyParentID: UUID? {
        if case .reply(_, let parent) = payload { return parent.id }
        return nil
    }

    /// The author's own menu offers Pin and Delete on what they wrote: posts
    /// and plantings, never a reply row (its id is the comment's) or a quest.
    var isOwnPostCandidate: Bool {
        guard !isPending, repostedBy == nil else { return false }
        switch payload {
        case .text, .planted: return true
        case .collected, .reply, .questCompleted: return false
        }
    }

    /// Only written posts can be deleted here. A planting's feed row is the
    /// seed's mirror, which goes when the seed does.
    var isDeletable: Bool {
        guard isOwnPostCandidate, case .text = payload else { return false }
        return true
    }
}
