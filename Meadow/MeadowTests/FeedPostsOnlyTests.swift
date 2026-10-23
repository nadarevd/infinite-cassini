import XCTest
@testable import Meadow

/// The Feed tab carries written posts only (055). Seeds live on profiles.
@MainActor
final class FeedPostsOnlyTests: XCTestCase {

    private func row(_ id: UUID, kind: String, body: String?, seedID: UUID? = nil, at: String) -> String {
        """
        {"id":"\(id)","kind":"\(kind)","body":\(body.map { "\"\($0)\"" } ?? "null"),"media":[],
         "seed_id":\(seedID.map { "\"\($0)\"" } ?? "null"),"place_ids":[],"place_name":null,
         "created_at":"\(at)","like_count":1,"repost_count":0,"comment_count":0,
         "actor_id":"\(UUID())","actor_handle":"p","actor_display_name":"P","actor_avatar_url":null,
         "actor_is_premium":false,"is_liked_by_me":false,"is_reposted_by_me":false,"actor_followed_by_me":true,
         "actor_is_curator":false,"actor_is_official":false,"is_pinned":false,"actor_level":1,
         "actor_badge_tier":null,"badge_kind":null}
        """
    }

    func testTheFeedCallsThePostsOnlyRPC() async throws {
        let a = UUID(), b = UUID()
        StubProtocol.reset([(200, "[\(row(a, kind: "post", body: "one", at: "2026-03-10T16:00:00+00:00")),\(row(b, kind: "post", body: "two", at: "2026-03-10T15:00:00+00:00"))]")])
        let backend = try PostgRESTBackend(auth: FakeAuth(), network: StubProtocol.session)
        let page = try await backend.postsFeed(scope: .following, place: nil, after: nil, limit: 2)
        check(StubProtocol.seen.first?.url?.path.hasSuffix("rpc/activity_feed_posts") == true, "calls the 055 RPC")
        check(page.items.map(\.id) == [a, b] && page.nextCursor != nil, "a full page of posts has a cursor")
        check(page.items.allSatisfy(\.isFeedPost), "posts only")
    }

    func testAServerWithout055AsksTheOldViewForPostsAndDropsSeeds() async throws {
        let post = UUID(), planted = UUID()
        StubProtocol.reset([
            (404, #"{"code":"PGRST202","message":"Could not find the function"}"#),
            (200, "[\(row(post, kind: "post", body: "hi", at: "2026-03-10T16:00:00+00:00")),\(row(planted, kind: "planted", body: nil, seedID: planted, at: "2026-03-10T15:00:00+00:00"))]"),
            (200, """
            [{"id":"\(planted)","user_id":"\(UUID())","provider":"apple_music","provider_track_id":"t","track_name":"Song",
              "artist_name":"Artist","album_art_url":"https://a/x","lat":43.6,"lng":-79.4,
              "created_at":"2026-03-10T13:00:00+00:00","expires_at":"2026-03-12T13:00:00+00:00","is_revealed":true}]
            """),
        ])
        let backend = try PostgRESTBackend(auth: FakeAuth(), network: StubProtocol.session)
        let page = try await backend.postsFeed(scope: .place, place: nil, after: nil, limit: 20)
        let fallback = StubProtocol.seen.dropFirst().first
        check(fallback?.url?.path.hasSuffix("activity_feed") == true, "read activity_feed instead")
        check(fallback?.url?.query?.contains("kind=eq.post") == true, "asks the view for posts, so pages stay full")
        check(page.items.map(\.id) == [post], "anything that is not a post is dropped on arrival")
    }

    func testTheDemoFeedIsPostsOnlyAndPagesCleanly() async throws {
        let backend = MockBackend()
        var cursor: String?
        var seen: [UUID] = []
        repeat {
            let page = try await backend.postsFeed(scope: .place, place: nil, after: cursor, limit: 3)
            check(page.items.allSatisfy(\.isFeedPost), "no seed activity on a page")
            seen += page.items.map(\.id)
            cursor = page.nextCursor
        } while cursor != nil && seen.count < 500
        let all = try await backend.activityFeed(scope: .place, place: nil, after: nil, limit: .max).items
        check(seen == all.filter(\.isFeedPost).map(\.id), "every post once, in order")
    }

    func testAPlantingIsNeverFoldedIntoTheFeed() {
        let me = ActivityActor(id: UUID(), displayName: "Me", handle: "me")
        let seed = Seed(id: UUID(), planterID: me.id,
                        track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "Song", artistName: "Artist"),
                        latitude: 0, longitude: 0, createdAt: .now, expiresAt: .now.addingTimeInterval(86_400))
        let planted = Activity(id: seed.id, actor: me, createdAt: .now, payload: .planted(seed), counts: .init())
        let post = Activity(id: UUID(), actor: me, createdAt: .now,
                            payload: .text(body: "hello", media: [], seed: nil), counts: .init())
        var items: [Activity] = []
        PostTimeline.apply(.created(planted, placeIDs: nil), to: &items, in: .feed(.place, place: nil))
        check(items.isEmpty, "a planting stays out of the Feed")
        PostTimeline.apply(.created(post, placeIDs: nil), to: &items, in: .feed(.place, place: nil))
        check(items.map(\.id) == [post.id], "a post goes in")
    }

    func testEmptyFeedCopyInvitesAPost() {
        for scope in FeedScope.allCases {
            let message = scope.emptyMessage(nil)
            check(!message.localizedCaseInsensitiveContains("plant"), "\(scope) does not ask for a planting")
            check(!message.contains("\u{2014}") && !message.lowercased().contains("forever"), "house style")
        }
    }
}
