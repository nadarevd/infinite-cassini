import XCTest
@testable import Meadow

/// Tests for how a `PostChange` lands in each list (`PostTimeline`): a new
/// post in the feed and on its author's wall, the pending row swapped for the
/// server's, a delete reaching every copy and every reply, and one pinned
/// post per person.
final class PostTimelineTests: XCTestCase {

    private let alice = ActivityActor(id: UUID(), displayName: "Alice", handle: "alice")
    private let bob = ActivityActor(id: UUID(), displayName: "Bob", handle: "bob")

    private func post(_ author: ActivityActor, hoursAgo: Double, pinned: Bool = false,
                      pending: Bool = false) -> Activity {
        Activity(id: UUID(), actor: author, createdAt: Date(timeIntervalSinceNow: -hoursAgo * 3600),
                 payload: .text(body: "h\(hoursAgo)", media: [], seed: nil), counts: .init(),
                 isPinned: pinned, isPending: pending)
    }

    private func reply(_ author: ActivityActor, to parent: Activity) -> Activity {
        Activity(id: UUID(), actor: author, createdAt: .now,
                 payload: .reply(text: "yes", parent: parent), counts: .init())
    }

    private var wall: TimelineScope { .lane(userID: alice.id, .posts) }

    // MARK: - Creating

    func testNewPostGoesToTheTopOfTheFeedAndTheAuthorsWall() {
        let old = post(bob, hoursAgo: 2)
        let new = post(alice, hoursAgo: 0, pending: true)

        var feed = [old]
        PostTimeline.apply(.created(new, placeIDs: []), to: &feed, in: .feed(.following, place: nil))
        XCTAssertEqual(feed.map(\.id), [new.id, old.id])

        var aliceWall: [Activity] = []
        PostTimeline.apply(.created(new, placeIDs: []), to: &aliceWall, in: wall)
        XCTAssertEqual(aliceWall.map(\.id), [new.id])

        var bobWall: [Activity] = []
        PostTimeline.apply(.created(new, placeIDs: []), to: &bobWall, in: .lane(userID: bob.id, .posts))
        check(bobWall.isEmpty, "somebody else's wall does not get it")

        var likes: [Activity] = []
        PostTimeline.apply(.created(new, placeIDs: []), to: &likes, in: .lane(userID: alice.id, .likes))
        check(likes.isEmpty, "only the Posts lane takes new posts")
    }

    func testRoomScopedFeedTakesOnlyPostsWrittenInThatRoom() {
        let room = Place(id: "queen-west", name: "Queen West", level: .neighbourhood)
        let new = post(alice, hoursAgo: 0)
        var feed: [Activity] = []
        PostTimeline.apply(.created(new, placeIDs: ["toronto"]), to: &feed, in: .feed(.place, place: room))
        check(feed.isEmpty, "a post from another room stays out")
        PostTimeline.apply(.created(new, placeIDs: ["queen-west", "toronto"]), to: &feed, in: .feed(.place, place: room))
        XCTAssertEqual(feed.count, 1, "a post from this room goes in")
    }

    func testNewPostSitsUnderAPinnedPost() {
        let pinned = post(alice, hoursAgo: 48, pinned: true)
        let older = post(alice, hoursAgo: 5)
        var items = [pinned, older]
        let new = post(alice, hoursAgo: 0)
        PostTimeline.apply(.created(new, placeIDs: nil), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [pinned.id, new.id, older.id])
    }

    func testCreatingTwiceDoesNotDuplicate() {
        let new = post(alice, hoursAgo: 0)
        var items = [new]
        PostTimeline.apply(.created(new, placeIDs: nil), to: &items, in: wall)
        XCTAssertEqual(items.count, 1)
    }

    // MARK: - Optimistic insert and reconcile

    func testConfirmedReplacesThePendingRow() {
        let pending = post(alice, hoursAgo: 0, pending: true)
        let real = post(alice, hoursAgo: 0)
        var items = [pending]
        PostTimeline.apply(.confirmed(pendingID: pending.id, real, placeIDs: nil), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [real.id])
        check(!items[0].isPending, "the server's row is not pending")
    }

    func testConfirmedDropsThePendingRowWhenARefreshAlreadyBroughtTheRealOne() {
        let pending = post(alice, hoursAgo: 0, pending: true)
        let real = post(alice, hoursAgo: 0)
        var items = [pending, real]
        PostTimeline.apply(.confirmed(pendingID: pending.id, real, placeIDs: nil), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [real.id])
    }

    func testConfirmedInsertsIntoAListThatLoadedAfterThePendingRow() {
        let real = post(alice, hoursAgo: 0)
        var items: [Activity] = []
        PostTimeline.apply(.confirmed(pendingID: UUID(), real, placeIDs: nil), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [real.id])
    }

    func testAFailedSendRollsThePendingRowBack() {
        let old = post(bob, hoursAgo: 1)
        let pending = post(alice, hoursAgo: 0, pending: true)
        var feed = [old]
        PostTimeline.apply(.created(pending, placeIDs: nil), to: &feed, in: .feed(.place, place: nil))
        PostTimeline.apply(.removed(pending), to: &feed, in: .feed(.place, place: nil))
        XCTAssertEqual(feed.map(\.id), [old.id])
    }

    // MARK: - Deleting

    func testDeleteReachesEveryCopyAndEveryReplyRow() {
        let target = post(alice, hoursAgo: 3)
        var reposted = target
        reposted.repostedBy = alice
        reposted.repostedAt = .now
        let other = post(alice, hoursAgo: 1)
        let answer = reply(bob, to: target)

        var wallItems = [reposted, other, target]
        PostTimeline.apply(.removed(target), to: &wallItems, in: wall)
        XCTAssertEqual(wallItems.map(\.id), [other.id], "the original and its repost both go")

        var replies = [answer]
        PostTimeline.apply(.removed(target), to: &replies, in: .lane(userID: bob.id, .replies))
        check(replies.isEmpty, "a reply row quoting the deleted post goes with it")

        var search = [target, other]
        PostTimeline.apply(.removed(target), to: &search, in: .search)
        XCTAssertEqual(search.map(\.id), [other.id])
    }

    func testAFailedDeleteComesBackInItsPlace() {
        let newer = post(alice, hoursAgo: 1)
        let target = post(alice, hoursAgo: 3)
        let older = post(alice, hoursAgo: 5)
        var items = [newer, older]
        PostTimeline.apply(.created(target, placeIDs: nil), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [newer.id, target.id, older.id])
    }

    func testPostCountFollowsCreateAndDelete() {
        let mine = post(alice, hoursAgo: 0)
        XCTAssertEqual(PostChange.created(mine, placeIDs: nil).postCountDelta(for: alice.id), 1)
        XCTAssertEqual(PostChange.removed(mine).postCountDelta(for: alice.id), -1)
        XCTAssertEqual(PostChange.created(mine, placeIDs: nil).postCountDelta(for: bob.id), 0)
        XCTAssertEqual(PostChange.confirmed(pendingID: UUID(), mine, placeIDs: nil).postCountDelta(for: alice.id), 0,
                       "confirming the pending post does not count it twice")
        var repost = mine
        repost.repostedBy = alice
        XCTAssertEqual(PostChange.removed(repost).postCountDelta(for: alice.id), 0, "reposts are not counted")
    }

    // MARK: - Pinning

    func testPinMovesThePostToTheTopOfTheWall() {
        let newest = post(alice, hoursAgo: 1)
        let target = post(alice, hoursAgo: 5)
        var items = [newest, target]
        PostTimeline.apply(.pinned(authorID: alice.id, post: target), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [target.id, newest.id], "pinned on top, not also further down")
        check(items[0].isPinned, "marked pinned")
    }

    func testPinningAnotherReplacesItAndTheOldOneGoesBackInItsPlace() {
        let first = post(alice, hoursAgo: 9, pinned: true)
        let newest = post(alice, hoursAgo: 1)
        let middle = post(alice, hoursAgo: 4)
        let oldest = post(alice, hoursAgo: 20)
        var items = [first, newest, middle, oldest]
        PostTimeline.apply(.pinned(authorID: alice.id, post: middle), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [middle.id, newest.id, first.id, oldest.id])
        XCTAssertEqual(items.filter(\.isPinned).map(\.id), [middle.id], "one pinned post at a time")
    }

    func testUnpinPutsItBackAndClearsTheFlag() {
        let pinned = post(alice, hoursAgo: 9, pinned: true)
        let newest = post(alice, hoursAgo: 1)
        var items = [pinned, newest]
        PostTimeline.apply(.pinned(authorID: alice.id, post: nil), to: &items, in: wall, reachedEnd: true)
        XCTAssertEqual(items.map(\.id), [newest.id, pinned.id])
        check(items.allSatisfy { !$0.isPinned }, "nothing pinned")
    }

    func testAnUnpinnedPostOlderThanTheLoadedPageWaitsForTheNextPage() {
        let pinned = post(alice, hoursAgo: 100, pinned: true)
        let newest = post(alice, hoursAgo: 1)
        var items = [pinned, newest]
        PostTimeline.apply(.pinned(authorID: alice.id, post: nil), to: &items, in: wall, reachedEnd: false)
        XCTAssertEqual(items.map(\.id), [newest.id], "the next page brings it, rather than it sitting out of order")
    }

    func testPinFlagsEveryCopyInTheFeedWithoutReordering() {
        let first = post(alice, hoursAgo: 1, pinned: true)
        let second = post(alice, hoursAgo: 2)
        let bobs = post(bob, hoursAgo: 3, pinned: true)
        var feed = [first, second, bobs]
        PostTimeline.apply(.pinned(authorID: alice.id, post: second), to: &feed, in: .feed(.place, place: nil))
        XCTAssertEqual(feed.map(\.id), [first.id, second.id, bobs.id], "the feed keeps time order")
        XCTAssertEqual(feed.map(\.isPinned), [false, true, true], "only Alice's flags change")
    }

    func testDeletingThePinnedPostEmptiesTheTop() {
        let pinned = post(alice, hoursAgo: 9, pinned: true)
        let newest = post(alice, hoursAgo: 1)
        var items = [pinned, newest]
        PostTimeline.apply(.removed(pinned), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [newest.id])
    }

    func testAFailedDeleteOfThePinnedPostPutsItBackOnTop() {
        let pinned = post(alice, hoursAgo: 9, pinned: true)
        let newest = post(alice, hoursAgo: 1)
        var items = [newest]
        PostTimeline.apply(.created(pinned, placeIDs: nil), to: &items, in: wall)
        XCTAssertEqual(items.map(\.id), [pinned.id, newest.id])
    }

    func testAFailedPinAsksTheWallToReload() {
        XCTAssertTrue(PostTimeline.needsReload(after: .stale(authorID: alice.id), in: wall))
        XCTAssertFalse(PostTimeline.needsReload(after: .stale(authorID: alice.id), in: .lane(userID: bob.id, .posts)))
        XCTAssertFalse(PostTimeline.needsReload(after: .stale(authorID: alice.id), in: .feed(.place, place: nil)))
    }

    func testWallPageHeadsWithThePinnedPostOnce() {
        let pinned = post(alice, hoursAgo: 9)
        let newer = post(alice, hoursAgo: 1)
        var repost = pinned
        repost.repostedBy = alice
        repost.repostedAt = .now
        let page = PostTimeline.wallPage(pinned: pinned, merged: [repost, newer, pinned], limit: 20)
        XCTAssertEqual(page.map(\.timelineID), [pinned.timelineID, repost.timelineID, newer.timelineID],
                       "the repost stays (it is its own entry); the original is not repeated")
        check(page[0].isPinned, "the head is marked pinned")
        XCTAssertEqual(PostTimeline.wallPage(pinned: nil, merged: [newer, pinned], limit: 1).map(\.id), [newer.id])
    }

    // MARK: - Replies

    func testReplyMovesCountsAndLandsInTheRepliersLane() {
        let target = post(alice, hoursAgo: 2)
        let answer = reply(bob, to: target)

        var feed = [target]
        PostTimeline.apply(.replied(answer), to: &feed, in: .feed(.place, place: nil))
        XCTAssertEqual(feed[0].counts.comments, 1)

        var lane: [Activity] = []
        PostTimeline.apply(.replied(answer), to: &lane, in: .lane(userID: bob.id, .replies))
        XCTAssertEqual(lane.map(\.id), [answer.id])

        PostTimeline.apply(.unreplied(answer), to: &feed, in: .feed(.place, place: nil))
        PostTimeline.apply(.unreplied(answer), to: &lane, in: .lane(userID: bob.id, .replies))
        XCTAssertEqual(feed[0].counts.comments, 0)
        check(lane.isEmpty, "a failed reply leaves the lane")
    }

    // MARK: - Own-post menu

    func testOnlyWrittenPostsAreDeletableAndNothingPendingIsActionable() {
        XCTAssertTrue(post(alice, hoursAgo: 1).isDeletable)
        XCTAssertFalse(post(alice, hoursAgo: 1, pending: true).isOwnPostCandidate)
        XCTAssertFalse(reply(alice, to: post(bob, hoursAgo: 1)).isOwnPostCandidate)
        var repost = post(bob, hoursAgo: 1)
        repost.repostedBy = alice
        XCTAssertFalse(repost.isOwnPostCandidate, "a repost row is not the author's post to pin")
    }
}
