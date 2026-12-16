import Foundation

/// What a person does to their own posts: write one, reply, delete, pin.
///
/// Every action is optimistic. The change is announced as a `PostChange` the
/// moment the person acts, so the feed, their profile and its counts move at
/// once; the write follows, and only a failure announces the way back, with
/// a toast so a post that vanishes again does not read as a glitch.
///
/// Owned by `AppModel` so there is one of it, and talking to screens only
/// through announcements, so no screen has to know which others are open.
@MainActor
@Observable
final class PostActions {
    /// What a person wrote, kept when it fails to send so the composer can
    /// offer it again instead of losing their words.
    struct Draft: Equatable {
        var text: String
        var media: [PostMedia]
        var seed: Seed?
        /// The post this one carries inside it (062).
        var quoting: Activity?
    }

    /// The last post that failed to send. The composer opens with it.
    var failedDraft: Draft?

    private let backend: MeadowBackend
    private let toasts: ToastCenter
    /// Where changes go. `PostChange.post` in the app; a recorder in tests.
    private let announce: (PostChange) -> Void

    init(backend: MeadowBackend, toasts: ToastCenter,
         announce: @escaping (PostChange) -> Void = { $0.post() }) {
        self.backend = backend
        self.toasts = toasts
        self.announce = announce
    }

    // MARK: - Posting

    /// Shows the post now, then writes it. Returns the write so a caller
    /// (or a test) can wait for the outcome; the app does not.
    @discardableResult
    func publish(_ draft: Draft, by author: ActivityActor, at location: WriteLocation?) -> Task<Void, Never> {
        publish(draft, by: author, placeIDs: location?.placeIDs, placeName: location?.placeName) { [backend] in
            let posted = try await backend.post(draft.text, media: draft.media,
                                                seedID: draft.seed?.id, at: location)
            if let quoted = draft.quoting {
                do {
                    try await backend.setQuote(postID: posted.id, quotedID: quoted.id)
                } catch {
                    // A quote without what it quotes is a different post from
                    // the one written. Take it back; the draft is kept.
                    try? await backend.deletePost(posted.id)
                    throw error
                }
            }
            return posted
        }
    }

    /// The optimistic path, with the write passed in so tests can fail it.
    func publish(_ draft: Draft, by author: ActivityActor, placeIDs: [String]?, placeName: String?,
                 send: @escaping () async throws -> Activity) -> Task<Void, Never> {
        // Checked before the post appears, so it is never shown and then
        // taken back. The backend checks again on the way out.
        if ObjectionableText.contains(draft.text) {
            failedDraft = draft
            toasts.error(ObjectionableText.message)
            return Task {}
        }
        let pending = Activity(id: UUID(), actor: author, createdAt: .now,
                               payload: .text(body: draft.text, media: draft.media, seed: draft.seed),
                               counts: .init(), placeName: placeName, isPending: true)
        failedDraft = nil
        announce(.created(pending, placeIDs: placeIDs))
        return Task {
            do {
                let posted = try await send()
                announce(.confirmed(pendingID: pending.id, posted, placeIDs: placeIDs))
            } catch {
                announce(.removed(pending))
                failedDraft = draft
                toasts.error(error is ObjectionableText.Refused
                             ? ObjectionableText.message
                             : "Your post didn't send. It's saved in the composer.")
            }
        }
    }

    // MARK: - Deleting

    /// Takes the post off every list now; puts it back if the server says no.
    @discardableResult
    func delete(_ post: Activity) -> Task<Void, Never> {
        delete(post) { [backend] in try await backend.deletePost(post.id) }
    }

    func delete(_ post: Activity, send: @escaping () async throws -> Void) -> Task<Void, Never> {
        announce(.removed(post))
        return Task {
            do {
                try await send()
                toasts.show("Post deleted", symbol: "trash")
            } catch {
                // Back where it was. The room it was written in is not known
                // here, so a feed scoped to a room picks it up on refresh.
                announce(.created(post, placeIDs: nil))
                toasts.error("That post couldn't be deleted. Try again.")
            }
        }
    }

    // MARK: - Pinning

    /// Pins `post` to its author's profile, replacing any other, or unpins it.
    @discardableResult
    func setPinned(_ pinned: Bool, _ post: Activity) -> Task<Void, Never> {
        setPinned(pinned, post) { [backend] in try await backend.setPinnedPost(pinned ? post.id : nil) }
    }

    func setPinned(_ pinned: Bool, _ post: Activity, send: @escaping () async throws -> Void) -> Task<Void, Never> {
        let author = post.actor.id
        announce(.pinned(authorID: author, post: pinned ? post : nil))
        return Task {
            do {
                try await send()
                toasts.show(pinned ? "Pinned to your profile" : "Unpinned", symbol: "pin")
            } catch {
                // An unpin that failed leaves this post pinned, which is known.
                // A pin that failed leaves whatever was pinned before, which is
                // not known here, so the author's lanes ask the server.
                announce(pinned ? .stale(authorID: author) : .pinned(authorID: author, post: post))
                toasts.error(pinned ? "That post couldn't be pinned. Try again."
                                    : "That post couldn't be unpinned. Try again.")
            }
        }
    }

    // MARK: - Replying

    /// Announces a reply as it is sent, so counts and the Replies lane move
    /// at once. `send` writes it and returns the server's comment.
    func reply(_ text: String, to parent: Activity, by author: ActivityActor,
               send: @escaping () async throws -> SeedComment) -> Task<SeedComment?, Never> {
        if ObjectionableText.contains(text) {
            toasts.error(ObjectionableText.message)
            return Task { nil }
        }
        let pending = Activity(id: UUID(), actor: author, createdAt: .now,
                               payload: .reply(text: text, parent: parent),
                               counts: .init(), placeName: parent.placeName, isPending: true)
        announce(.replied(pending))
        return Task {
            do {
                let comment = try await send()
                // Swapped for the real row so the lane's copy has the real id.
                announce(.unreplied(pending))
                announce(.replied(Activity(id: comment.id, actor: author, createdAt: comment.createdAt,
                                           payload: pending.payload, counts: .init(),
                                           placeName: parent.placeName)))
                return comment
            } catch {
                announce(.unreplied(pending))
                toasts.error(error is ObjectionableText.Refused ? ObjectionableText.message
                                                                : "Your reply didn't send. Try again.")
                return nil
            }
        }
    }
}
