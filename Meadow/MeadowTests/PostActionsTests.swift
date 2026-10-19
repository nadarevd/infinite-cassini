import XCTest
@testable import Meadow

/// Tests for the optimistic post actions (`PostActions`): each one announces
/// its change before the write, and only a failed write announces the way
/// back. The writes are passed in, so a failure needs no network.
@MainActor
final class PostActionsTests: XCTestCase {

    private struct Refused: Error {}

    private let me = ActivityActor(id: UUID(), displayName: "Me", handle: "me_myself")
    private var announced: [PostChange] = []

    private func actions() -> PostActions {
        PostActions(backend: MockBackend(), toasts: ToastCenter()) { [weak self] in self?.announced.append($0) }
    }

    private func written(_ text: String) -> Activity {
        Activity(id: UUID(), actor: me, createdAt: .now,
                 payload: .text(body: text, media: [], seed: nil), counts: .init())
    }

    /// Folds what was announced into one wall, the way a profile lane does.
    private func wall(from start: [Activity] = []) -> [Activity] {
        var items = start
        for change in announced {
            PostTimeline.apply(change, to: &items, in: .lane(userID: me.id, .posts), reachedEnd: true)
        }
        return items
    }

    func testPublishShowsThePostAtOnceThenSwapsInTheServersRow() async {
        let server = written("hello")
        let task = actions().publish(.init(text: "hello", media: [], seed: nil), by: me,
                                     placeIDs: ["queen-west"], placeName: "Queen West") { server }
        guard case .created(let pending, let rooms) = announced.first else { return XCTFail("nothing shown") }
        check(pending.isPending, "the first row is pending")
        XCTAssertEqual(rooms, ["queen-west"])
        XCTAssertEqual(wall().map(\.id), [pending.id], "on the wall before the server answers")

        await task.value
        XCTAssertEqual(wall().map(\.id), [server.id], "the server's row replaces it")
    }

    func testAFailedPublishRollsBackAndKeepsTheDraft() async {
        let posts = actions()
        let draft = PostActions.Draft(text: "lost?", media: [], seed: nil)
        await posts.publish(draft, by: me, placeIDs: nil, placeName: nil) { throw Refused() }.value
        check(wall().isEmpty, "the pending post is taken back")
        XCTAssertEqual(posts.failedDraft, draft, "the words are kept for the composer")
        let count = announced.reduce(0) { $0 + $1.postCountDelta(for: me.id) }
        XCTAssertEqual(count, 0, "the post count ends where it started")
    }

    /// The server's text filter (MWT01) refuses after the row is shown: it
    /// is taken back, the draft kept, and the person told why.
    func testAServerTextRefusalRollsBackWithTheFilterMessage() async {
        let toasts = ToastCenter()
        let posts = PostActions(backend: MockBackend(), toasts: toasts) { [weak self] in self?.announced.append($0) }
        let draft = PostActions.Draft(text: "fine words", media: [], seed: nil)
        await posts.publish(draft, by: me, placeIDs: nil, placeName: nil) { throw ObjectionableText.Refused() }.value
        check(wall().isEmpty, "the pending post is taken back")
        XCTAssertEqual(posts.failedDraft, draft)
        XCTAssertEqual(toasts.toasts.last?.text, ObjectionableText.message)
    }

    func testARefusedReplyIsTakenBackWithTheFilterMessage() async {
        let toasts = ToastCenter()
        let posts = PostActions(backend: MockBackend(), toasts: toasts) { [weak self] in self?.announced.append($0) }
        let parent = written("parent")
        let comment = await posts.reply("fine words", to: parent, by: me) { throw ObjectionableText.Refused() }.value
        XCTAssertNil(comment)
        XCTAssertEqual(announced.count, 2, "announced, then taken back")
        XCTAssertEqual(toasts.toasts.last?.text, ObjectionableText.message)
    }

    func testDeleteRemovesAtOnceAndOnlyAFailurePutsItBack() async {
        let keep = written("keep")
        let target = written("bye")
        let posts = actions()

        await posts.delete(target) {}.value
        XCTAssertEqual(wall(from: [target, keep]).map(\.id), [keep.id])

        announced = []
        await posts.delete(target) { throw Refused() }.value
        XCTAssertEqual(Set(wall(from: [target, keep]).map(\.id)), [target.id, keep.id], "back after a failed delete")
    }

    func testPinThenPinAnotherKeepsOnePinned() async {
        let first = written("first")
        let second = written("second")
        let posts = actions()
        await posts.setPinned(true, first) {}.value
        await posts.setPinned(true, second) {}.value
        let items = wall(from: [second, first])
        XCTAssertEqual(items.first?.id, second.id)
        XCTAssertEqual(items.filter(\.isPinned).map(\.id), [second.id])
    }

    func testAFailedUnpinPinsItAgainAndAFailedPinAsksForAReload() async {
        var pinned = written("pinned")
        pinned.isPinned = true
        let posts = actions()

        await posts.setPinned(false, pinned) { throw Refused() }.value
        XCTAssertEqual(wall(from: [pinned]).filter(\.isPinned).map(\.id), [pinned.id])

        announced = []
        await posts.setPinned(true, written("other")) { throw Refused() }.value
        guard case .stale(let author) = announced.last else { return XCTFail("no reload asked for") }
        XCTAssertEqual(author, me.id)
    }

    func testReplyCountsAtOnceAndAFailureTakesItBack() async {
        let parent = written("question")
        let posts = actions()
        let comment = SeedComment(id: UUID(), seedID: parent.id, authorID: me.id, authorHandle: me.handle,
                                  authorDisplayName: me.displayName, text: "answer", createdAt: .now)
        let sent = await posts.reply("answer", to: parent, by: me) { comment }.value
        XCTAssertEqual(sent?.id, comment.id)
        var feed = [parent]
        for change in announced { PostTimeline.apply(change, to: &feed, in: .feed(.place, place: nil)) }
        XCTAssertEqual(feed[0].counts.comments, 1, "counted once, not twice, after the swap")

        announced = []
        let failed = await posts.reply("again", to: parent, by: me) { throw Refused() }.value
        XCTAssertNil(failed)
        feed = [parent]
        for change in announced { PostTimeline.apply(change, to: &feed, in: .feed(.place, place: nil)) }
        XCTAssertEqual(feed[0].counts.comments, 0)
    }

    func testMockBackendPinsAndDeletesOnlyYourOwnPosts() async throws {
        let backend = MockBackend()
        let mine = try await backend.post("pin me", media: [], seedID: nil, at: nil)
        try await backend.setPinnedPost(mine.id)
        let lane = try await backend.activity(by: backend.currentUserID, lane: .posts, limit: 20, before: nil)
        XCTAssertEqual(lane.first?.id, mine.id)
        check(lane.first?.isPinned == true, "the wall heads with the pinned post")

        do {
            try await backend.setPinnedPost(UUID())
            XCTFail("pinning something that is not yours must be refused")
        } catch BackendError.constraint(let code, _) {
            XCTAssertEqual(code, "MW007")
        }

        try await backend.deletePost(mine.id)
        let after = try await backend.activity(by: backend.currentUserID, lane: .posts, limit: 20, before: nil)
        check(!after.contains { $0.id == mine.id }, "deleted from the wall")
        check(!after.contains(where: \.isPinned), "and no longer pinned")
    }

    func testTheBackendPathsAnnounceAndWrite() async throws {
        let backend = MockBackend()
        let posts = PostActions(backend: backend, toasts: ToastCenter()) { [weak self] in self?.announced.append($0) }
        await posts.publish(.init(text: "via the backend", media: [], seed: nil), by: me, at: nil).value
        guard case .confirmed(_, let real, _) = announced.last else { return XCTFail("not confirmed") }
        await posts.setPinned(true, real).value
        var lane = try await backend.activity(by: backend.currentUserID, lane: .posts, limit: 20, before: nil)
        XCTAssertEqual(lane.first?.id, real.id, "pinned through the backend")
        await posts.delete(real).value
        lane = try await backend.activity(by: backend.currentUserID, lane: .posts, limit: 20, before: nil)
        check(!lane.contains { $0.id == real.id }, "deleted through the backend")
    }

    func testChangesTravelThroughNotificationCenter() {
        let post = written("broadcast")
        let received = expectation(forNotification: .meadowPostDidChange, object: nil) { note in
            guard case .removed(let gone) = PostChange.from(note) else { return false }
            return gone.id == post.id
        }
        PostChange.removed(post).post()
        wait(for: [received], timeout: 1)
        var items = [post]
        PostTimeline.apply(.stale(authorID: me.id), to: &items, in: .search)
        PostTimeline.apply(.created(written("x"), placeIDs: nil), to: &items, in: .search)
        XCTAssertEqual(items.map(\.id), [post.id], "search ignores new posts and reloads")
    }
}
