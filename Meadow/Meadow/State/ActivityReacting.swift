import Foundation

/// A list of activities somebody can react to.
///
/// Every surface that shows a row offers the same reactions, and all of them
/// are optimistic: the count moves now and is put back only if the write
/// actually fails. That rollback is the part that is easy to leave out, so it
/// lives here once rather than being re-typed on each screen — which is how the
/// profile lanes ended up shipping with `onLike: {}`.
@MainActor
protocol ActivityReacting: AnyObject {
    var items: [Activity] { get set }
    var backend: MeadowBackend { get }
}

extension ActivityReacting {
    func toggleLike(_ activity: Activity) {
        mutate(activity) { item in
            item.isLikedByMe.toggle()
            item.counts.likes += item.isLikedByMe ? 1 : -1
        } write: { [backend = self.backend] liked in
            // Keyed on the activity rather than on the seed it may carry. The
            // seed-shaped write silently dropped every like on a written post,
            // which is why liked posts never reached the Likes lane.
            try await backend.setLiked(liked, activityID: activity.id)
        } reads: {
            $0.isLikedByMe
        } broadcast: { [weak self] liked in
            ActivityReactionChange(activityID: activity.id, liked: liked,
                                   source: self.map(ObjectIdentifier.init))
        }
    }

    func toggleRepost(_ activity: Activity) {
        mutate(activity) { item in
            item.isRepostedByMe.toggle()
            item.counts.reposts += item.isRepostedByMe ? 1 : -1
        } write: { [backend = self.backend] reposted in
            try await backend.setReposted(reposted, activityID: activity.id)
        } reads: {
            $0.isRepostedByMe
        } broadcast: { [weak self] reposted in
            ActivityReactionChange(activityID: activity.id, reposted: reposted,
                                   source: self.map(ObjectIdentifier.init))
        }
    }

    /// Drops every entry for a post that has just been blocked, muted or
    /// reported away, and everything else by the same person on screen.
    ///
    /// The server has already stopped returning them, but this list was
    /// fetched before that was true — so without this the row sits there until
    /// the next refresh, which reads as the button not having worked.
    func hide(_ activity: Activity) {
        items.removeAll { $0.id == activity.id || $0.actor.id == activity.actor.id }
    }

    /// Someone else's reaction, landing here. Patched in place rather than
    /// refetched: a list you have scrolled must not jump because a like
    /// happened on another screen.
    ///
    /// Every entry for that post, not the first one: a wall can carry the same
    /// post twice — once as written, once as reposted — and one stale copy
    /// showing a different like count is worse than no propagation at all.
    func absorb(_ change: ActivityReactionChange) {
        guard change.source != ObjectIdentifier(self) else { return }
        for index in items.indices where items[index].id == change.activityID {
            change.apply(to: &items[index])
        }
    }

    /// Apply, send, and put the reaction back if the send fails. Only a send
    /// that succeeded is announced to the rest of the app.
    ///
    /// Applied to every entry for the post for the reason `absorb` explains,
    /// and rolled back field by field rather than by restoring the whole item:
    /// the entries differ in their repost attribution, so assigning one back
    /// over the other would strip the "You reposted" line off the copy that
    /// earned it.
    func mutate(_ activity: Activity,
                _ apply: (inout Activity) -> Void,
                write: @escaping @Sendable (Bool) async throws -> Void,
                reads: (Activity) -> Bool,
                broadcast: @escaping (Bool) -> ActivityReactionChange) {
        let targets = items.indices.filter { items[$0].id == activity.id }
        guard let first = targets.first else { return }
        let before = items[first]
        for index in targets { apply(&items[index]) }
        let now = reads(items[first])

        Task { [weak self] in
            do {
                try await write(now)
                broadcast(now).post()
            } catch {
                guard let self else { return }
                for index in self.items.indices where self.items[index].id == before.id {
                    self.items[index].counts = before.counts
                    self.items[index].isLikedByMe = before.isLikedByMe
                    self.items[index].isRepostedByMe = before.isRepostedByMe
                }
                // Put back without a word, the tap reads as a glitch.
                NotificationCenter.default.post(name: .meadowReactionFailed,
                                                object: error.localizedDescription)
            }
        }
    }
}
