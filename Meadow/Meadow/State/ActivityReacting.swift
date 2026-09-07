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

    /// Someone else's reaction, landing here. Patched in place rather than
    /// refetched: a list you have scrolled must not jump because a like
    /// happened on another screen.
    func absorb(_ change: ActivityReactionChange) {
        guard change.source != ObjectIdentifier(self) else { return }
        guard let index = items.firstIndex(where: { $0.id == change.activityID }) else { return }
        change.apply(to: &items[index])
    }

    /// Apply, send, and put the whole item back if the send fails. Only a send
    /// that succeeded is announced to the rest of the app.
    func mutate(_ activity: Activity,
                _ apply: (inout Activity) -> Void,
                write: @escaping @Sendable (Bool) async throws -> Void,
                reads: (Activity) -> Bool,
                broadcast: @escaping (Bool) -> ActivityReactionChange) {
        guard let index = items.firstIndex(where: { $0.id == activity.id }) else { return }
        let before = items[index]
        apply(&items[index])
        let now = reads(items[index])

        Task { [weak self] in
            do {
                try await write(now)
                broadcast(now).post()
            } catch {
                guard let self,
                      let index = self.items.firstIndex(where: { $0.id == before.id }) else { return }
                self.items[index] = before
            }
        }
    }
}
