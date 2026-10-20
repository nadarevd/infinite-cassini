import XCTest
@testable import Meadow

/// The Feed's one item per person per day of plantings (052, Option B).
@MainActor
final class PlantingDayTests: XCTestCase {

    private let toronto = TimeZone(identifier: "America/Toronto")!

    private func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    private func seed(_ id: UUID = UUID(), at created: Date) -> Seed {
        Seed(id: id, planterID: UUID(),
             track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "Song", artistName: "Artist"),
             latitude: 0, longitude: 0, createdAt: created, expiresAt: created.addingTimeInterval(86_400))
    }

    private func actor(_ name: String) -> ActivityActor {
        ActivityActor(id: UUID(), displayName: name, handle: name.lowercased())
    }

    private func planted(_ who: ActivityActor, _ iso: String, place: String? = "Toronto") -> Activity {
        let at = date(iso)
        let seed = seed(at: at)
        return Activity(id: seed.id, actor: who, createdAt: at, payload: .planted(seed),
                        counts: .init(likes: 2), placeName: place)
    }

    // MARK: - The sentence

    func testTheSentenceSaysTodayYesterdayOrTheDate() {
        let cal = calendar(toronto)
        let now = date("2026-03-10T15:00:00Z")
        let day = PlantingDay(day: "2026-03-10", count: 23, seeds: [], seedIDs: [])
        check(day.summary(place: "the GTA", now: now, calendar: cal) == "planted 23 songs today in the GTA",
              "today, with the place")
        var older = day
        older.day = "2026-03-09"
        check(older.summary(place: nil, now: now, calendar: cal) == "planted 23 songs yesterday", "yesterday, no place")
        older.day = "2026-03-02"
        check(older.summary(place: "Leslieville", now: now, calendar: cal) == "planted 23 songs on March 2 in Leslieville",
              "an earlier day by name")
        older.day = "2025-12-30"
        check(older.summary(place: nil, now: now, calendar: cal).hasPrefix("planted 23 songs on December 30, 2025"),
              "another year names the year")
        let one = PlantingDay(day: "2026-03-10", count: 1, seeds: [], seedIDs: [])
        check(one.summary(place: nil, now: now, calendar: cal) == "planted 1 song today", "one song is singular")
        for text in [day.summary(place: "X", now: now, calendar: cal), older.summary(place: "X", now: now, calendar: cal)] {
            check(!text.contains("\u{2014}") && !text.lowercased().contains("forever"), "copy rules")
        }
    }

    func testTodayFollowsTheReadersZoneAcrossMidnight() {
        // 23:30 in Toronto on the 10th is the 11th in UTC.
        let now = date("2026-03-11T03:30:00Z")
        let day = PlantingDay(day: "2026-03-10", count: 2, seeds: [], seedIDs: [])
        check(day.summary(place: nil, now: now, calendar: calendar(toronto)) == "planted 2 songs today", "Toronto")
        check(day.summary(place: nil, now: now, calendar: calendar(TimeZone(identifier: "UTC")!)) == "planted 2 songs yesterday",
              "UTC")
    }

    // MARK: - Grouping (the demo world's copy of the server's rule)

    func testOneItemPerPersonPerDayOthersUnchanged() {
        let barbara = actor("Barbara"), sam = actor("Sam")
        let post = Activity(id: UUID(), actor: barbara, createdAt: date("2026-03-10T16:00:00Z"),
                            payload: .text(body: "hi", media: [], seed: nil), counts: .init(likes: 4))
        let stream = [
            planted(barbara, "2026-03-11T04:30:00Z"),                // 00:30 on the 11th
            planted(barbara, "2026-03-11T03:30:00Z", place: "GTA"),  // 23:30 on the 10th
            post,
            planted(sam, "2026-03-10T15:00:00Z"),
            planted(barbara, "2026-03-10T14:00:00Z"),
            planted(barbara, "2026-03-10T13:00:00Z"),
        ]
        let items = PlantingDayGrouping.group(stream, calendar: calendar(toronto))
        check(items.count == 4, "the 11th, the 10th as one, the post, Sam's single")
        check({ if case .planted = items[0].payload { return true }; return false }(), "a lone planting stays a planted row")
        guard case .plantedDay(let day) = items[1].payload else { return XCTFail("the 10th is a day item") }
        check(day.count == 3 && day.day == "2026-03-10" && day.seeds.count == 3, "three songs on the 10th")
        check(items[1].id == stream[1].id && items[1].createdAt == stream[1].createdAt, "the newest planting's id and time")
        check(items[1].placeName == "Toronto", "the place planted in most")
        check(items[1].counts == .init(), "a day carries no counts")
        check(items[2].id == post.id && items[2].counts.likes == 4, "the post is untouched")
        check(items[3].actor.id == sam.id, "Sam's single planting")

        let utc = PlantingDayGrouping.group(stream, calendar: calendar(TimeZone(identifier: "UTC")!))
        let days = utc.compactMap { item -> Int? in
            if case .plantedDay(let day) = item.payload { return day.count }
            return nil
        }
        check(days == [2, 2], "in UTC the 23:30 planting belongs to the 11th")
    }

    func testTheStripKeepsTheNewestTwelveAndCountsTheRest() {
        let w = actor("W")
        let stream = (0..<15).map { planted(w, String(format: "2026-03-08T15:%02d:00Z", 14 - $0)) }
        guard case .plantedDay(let day) = PlantingDayGrouping.group(stream, calendar: calendar(toronto)).first?.payload else {
            return XCTFail("one day item")
        }
        check(day.count == 15 && day.seeds.count == 12 && day.hiddenCount == 3, "12 drawn, +3")
        check(day.seeds.first?.id == stream.first?.seed?.id, "newest first")
    }

    // MARK: - Moderation and the rest of the app

    func testADayActsOnThePlanterAndIsNotAPost() {
        let barbara = actor("Barbara")
        let item = Activity(id: UUID(), actor: barbara, createdAt: .now,
                            payload: .plantedDay(PlantingDay(day: "2026-03-10", count: 2, seeds: [], seedIDs: [])),
                            counts: .init())
        check(item.reportSubject == .profile(barbara.id), "Report names the account")
        check(!item.isOwnPostCandidate && !item.isDeletable, "no pin or delete on a day")
        check(item.seed == nil, "no single seed")
    }

    // MARK: - The server's page

    func testTheBackendDecodesADayAndDropsSongsTheReaderCannotSee() async throws {
        let s1 = UUID(), s2 = UUID(), hidden = UUID(), actorID = UUID(), postID = UUID()
        let day = """
        {"id":"\(s1)","kind":"planted_day","body":null,"media":[],"seed_id":"\(s1)","place_ids":["city:toronto"],
         "place_name":"the GTA","created_at":"2026-03-11T03:30:00+00:00","like_count":0,"repost_count":0,
         "comment_count":0,"actor_id":"\(actorID)","actor_handle":"barbara","actor_display_name":"Barbara",
         "actor_avatar_url":null,"actor_is_premium":false,"is_liked_by_me":false,"is_reposted_by_me":false,
         "actor_followed_by_me":true,"actor_is_curator":false,"actor_is_official":false,"is_pinned":false,
         "actor_level":1,"actor_badge_tier":null,"badge_kind":null,
         "seed_count":23,"seed_ids":["\(s1)","\(hidden)","\(s2)"],"seed_art_urls":["https://a/1",null,"https://a/2"],
         "planted_day":"2026-03-10"}
        """
        let post = """
        {"id":"\(postID)","kind":"post","body":"hello","media":[],"seed_id":null,"place_ids":[],
         "place_name":null,"created_at":"2026-03-10T16:00:00+00:00","like_count":3,"repost_count":0,
         "comment_count":1,"actor_id":"\(actorID)","actor_handle":"barbara","actor_display_name":"Barbara",
         "actor_avatar_url":null,"actor_is_premium":false,"is_liked_by_me":true,"is_reposted_by_me":false,
         "actor_followed_by_me":true,"actor_is_curator":false,"actor_is_official":false,"is_pinned":false,
         "actor_level":1,"actor_badge_tier":null,"badge_kind":null,
         "seed_count":1,"seed_ids":null,"seed_art_urls":null,"planted_day":"2026-03-10"}
        """
        func card(_ id: UUID) -> String {
            """
            {"id":"\(id)","user_id":"\(actorID)","provider":"apple_music","provider_track_id":"t","track_name":"Song",
             "artist_name":"Artist","album_art_url":"https://a/x","lat":43.6,"lng":-79.4,
             "created_at":"2026-03-10T13:00:00+00:00","expires_at":"2026-03-12T13:00:00+00:00","is_revealed":true}
            """
        }
        StubProtocol.reset([(200, "[\(day),\(post)]"), (200, "[\(card(s1)),\(card(s2))]")])
        let backend = try PostgRESTBackend(auth: FakeAuth(), network: StubProtocol.session)
        let page = try await backend.plantingDayFeed(scope: .following, place: nil, after: nil, limit: 2, timeZone: toronto)

        check(StubProtocol.seen.first?.url?.path.hasSuffix("rpc/activity_feed_days") == true, "calls the 052 RPC")
        let sent = StubProtocol.seen.first.flatMap { request -> [String: Any]? in
            let body = request.httpBody ?? request.httpBodyStream.map { stream -> Data in
                stream.open(); defer { stream.close() }
                var data = Data(); var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable { let n = stream.read(&buffer, maxLength: 4096); if n <= 0 { break }; data.append(buffer, count: n) }
                return data
            }
            return body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        }
        check(sent?["in_time_zone"] as? String == "America/Toronto" && sent?["in_following"] as? Bool == true
              && sent?["in_limit"] as? Int == 2, "sends the reader's zone, the scope and the limit")

        check(page.items.count == 2 && page.nextCursor != nil, "a full page has a cursor")
        guard case .plantedDay(let planted) = page.items[0].payload else { return XCTFail("a day item") }
        check(planted.count == 23 && planted.day == "2026-03-10", "count and day from the server")
        check(planted.seeds.map(\.id) == [s1, s2] && planted.hiddenCount == 21, "a song seed_cards withholds is left out")
        check(page.items[0].placeName == "the GTA", "the room name, never a point")
        guard case .text(let body, _, _) = page.items[1].payload else { return XCTFail("the post is a post") }
        check(body == "hello" && page.items[1].counts.likes == 3 && page.items[1].isLikedByMe, "the post is unchanged")
    }

    func testAServerWithout052FallsBackToTheOldFeed() async throws {
        StubProtocol.reset([(404, #"{"code":"PGRST202","message":"Could not find the function"}"#), (200, "[]")])
        let backend = try PostgRESTBackend(auth: FakeAuth(), network: StubProtocol.session)
        let page = try await backend.plantingDayFeed(scope: .place, place: nil, after: nil, limit: 20, timeZone: toronto)
        check(page.items.isEmpty && page.nextCursor == nil, "an empty old page")
        check(StubProtocol.seen.last?.url?.path.hasSuffix("activity_feed") == true, "read activity_feed instead")
    }
}
