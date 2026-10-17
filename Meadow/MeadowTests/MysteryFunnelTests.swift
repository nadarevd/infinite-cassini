import XCTest
import CoreLocation
@testable import Meadow

/// The mystery funnel (Figma `Meadow/Map Engagement` · 07): rustle beyond
/// 500 m, mysteries inside it, revealed for good inside the 50 m ring.
@MainActor
final class MysteryFunnelTests: XCTestCase {

    private let home = CLLocationCoordinate2D(latitude: 43.65905, longitude: -79.38245)
    private let me = UUID()
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func seed(north: Double, revealed: Bool = false, age: TimeInterval = 3_600) -> Seed {
        let spot = MockFixtures.offset(home, east: 0, north: north)
        var seed = Seed(id: UUID(), planterID: UUID(),
                        track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "T", artistName: "A"),
                        latitude: spot.latitude, longitude: spot.longitude,
                        createdAt: now.addingTimeInterval(-age), expiresAt: now.addingTimeInterval(86_400))
        seed.isRevealedToMe = revealed
        return revealed ? seed : seed.withholdingTrack()
    }

    // MARK: - Bands

    func testMysteriesAppearAt500AndGoBackToRustleOnlyPast550() {
        let near = seed(north: 300), edge = seed(north: 520), far = seed(north: 600)
        let seeds = [near, edge, far]
        let fresh = MysteryFunnel.hidden(seeds, at: home, viewer: me, previously: [])
        check(fresh == [far.id], "past 550 m is rustle; between the edges a seed already shown stays")
        let walkedBack = MysteryFunnel.hidden(seeds, at: home, viewer: me, previously: [edge.id, far.id])
        check(walkedBack == [edge.id, far.id], "between the edges a hidden seed stays hidden: no flicker")
        let inside = MysteryFunnel.hidden([seed(north: 499)], at: home, viewer: me, previously: Set([UUID()]))
        check(inside.isEmpty, "inside 500 m a mystery is always drawn")
    }

    func testRevealedSeedsAreDrawnAtAnyDistanceAndNothingHidesWithoutAFix() {
        let remembered = seed(north: 900, revealed: true)
        check(MysteryFunnel.hidden([remembered], at: home, viewer: me, previously: []).isEmpty,
              "a seed revealed once is drawn as itself, even beyond 500 m")
        check(MysteryFunnel.hidden([seed(north: 900)], at: nil, viewer: me, previously: []).isEmpty,
              "without a fix nothing can be measured, so nothing hides")
    }

    func testDueRevealsAreTheMysteriesInsideTheRingNearestFirst() {
        let near = seed(north: 10), edge = seed(north: 45), outside = seed(north: 60), shown = seed(north: 5, revealed: true)
        let due = MysteryFunnel.due([edge, outside, near, shown], at: home, viewer: me)
        check(due.map(\.id) == [near.id, edge.id], "inside 50 m, mysteries only, nearest first")
        check(MysteryFunnel.due([near], at: home, viewer: me, skipping: [near.id]).isEmpty,
              "a reveal already being asked is not asked twice")
    }

    func testRememberedRevealsFoldIntoAnOldServersAnswer() {
        var withSong = seed(north: 300, revealed: true)
        withSong.isRevealedToMe = false
        let withheld = seed(north: 300)
        var own = seed(north: 300, revealed: true)
        own.isRevealedToMe = false
        own.planterID = me
        let flagged = MysteryFunnel.remembering([withSong, withheld, own], revealed: [withSong.id, withheld.id],
                                                viewer: me)
        check(flagged[0].isRevealedToMe, "a seed this device revealed stays revealed")
        check(!flagged[1].isRevealedToMe, "a copy without its song cannot be revealed")
        check(flagged[2].isRevealedToMe, "your own seed is flagged, so clusters can show its face")
    }

    func testTheLocalCacheKeepsTheNewestAndSurvivesARead() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "MysteryFunnelTests"))
        defaults.removePersistentDomain(forName: "MysteryFunnelTests")
        let user = UUID(), first = UUID()
        var cache = RevealedSeeds(user: user, defaults: defaults)
        cache.insert([first, first])
        check(RevealedSeeds(user: user, defaults: defaults).ids == [first], "saved once, read back")
        check(RevealedSeeds(user: UUID(), defaults: defaults).ids.isEmpty, "per account")
        cache.insert((0..<RevealedSeeds.limit).map { _ in UUID() })
        check(cache.ids.count == RevealedSeeds.limit && !cache.set.contains(first), "the oldest go first")
    }

    // MARK: - Decoding

    func testAnUnrevealedRowDecodesAsAMysteryWithNoSong() throws {
        let mystery = try row(revealed: false).asSeed()
        check(mystery.isTrackWithheld && !mystery.isRevealedToMe, "no song, not revealed")
        check(mystery.track.artworkURL == nil && mystery.track.previewURL == nil && mystery.message == nil,
              "nothing about the song to show")
        check(mystery.planterMarkerSkin == .metallicGold, "the planter's skin still shows")
        let shown = try row(revealed: true).asSeed()
        check(shown.isRevealedToMe && shown.track.title == "Holocene", "a revealed row carries its song")
        let legacy = try row(revealed: nil).asSeed()
        check(!legacy.isRevealedToMe && !legacy.isTrackWithheld, "an old server's row has its song but no flag")
    }

    // MARK: - Seed cards (040)

    /// seed_cards from 040 on: a stranger's unrevealed seed has every song
    /// field null and is_revealed false, which must decode as a mystery.
    func testASeedCardWithoutItsSongDecodesAsAMystery() throws {
        let json = """
        {"id":"\(UUID().uuidString)","user_id":"\(UUID().uuidString)","provider":null,"provider_track_id":null,
         "track_name":null,"artist_name":null,"album_name":null,"album_art_url":null,"preview_url":null,
         "genre":null,"message":null,"lat":43.66,"lng":-79.38,"place_name":"Kensington",
         "created_at":"2026-10-01T12:00:00Z","expires_at":"2026-10-08T12:00:00Z",
         "deleted_author_tag":null,"is_revealed":false}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let card = try decoder.decode(PostgRESTBackend.SeedRow.self, from: Data(json.utf8)).asSeed()
        check(card.isTrackWithheld && card.visibility(viewer: me) == .mystery, "no song: a mystery")
        check(card.track.previewURL == nil && card.track.artworkURL == nil && card.message == nil, "nothing to play or show")
    }

    func testAMysteryFromTheFeedOpensItsCardNotThePlayer() {
        let model = AppModel()
        let mystery = seed(north: 2_000)
        model.open(mystery)
        check(model.seedPlayer.seed == nil, "the player does not open")
        check(model.mysterySeed?.seed.id == mystery.id, "the mystery card does")
        check(model.mysterySeed?.hasExactSpot == false, "a rounded spot gives no directions")
    }

    func testSharingAMysteryNamesNoSong() {
        let mystery = seed(north: 2_000)
        let activity = Activity(id: mystery.id,
                                actor: ActivityActor(id: UUID(), displayName: "Ana", handle: "ana", avatarURL: nil,
                                                     isPremium: false, isCurator: false, isOfficial: false, badgeTier: nil),
                                createdAt: now, payload: .planted(mystery), counts: .init(likes: 0, comments: 0, reposts: 0),
                                placeName: nil, isLikedByMe: false, isRepostedByMe: false, isPinned: false)
        check(!activity.shareText.contains(MusicTrack.withheld.title) && !activity.shareText.contains("Get closer"),
              "no placeholder song in the share")
    }

    func testTheDemoFeedAndProfilesHideUnrevealedSongs() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cards-\(UUID().uuidString).json")
        let backend = MockBackend(fileURL: file)
        await backend.bootstrap(around: home, places: [])
        let viewer = backend.currentUserID
        let page = try await backend.activityFeed(scope: .place, place: nil, after: nil, limit: 200)
        for item in page.items {
            guard case .planted(let seed) = item.payload else { continue }
            let known = seed.planterID == viewer || seed.isCollectedByMe || seed.isRevealedToMe
            check(known != seed.isTrackWithheld, "a feed seed carries its song exactly when it is known")
        }
    }

    // MARK: - Guards

    func testAMysteryNeverReachesThePlayer() {
        let player = SeedPlayer()
        player.open(seed(north: 10))
        check(player.seed == nil && player.detent == .hidden, "a seed without its song opens nothing")
        let shown = seed(north: 10, revealed: true)
        player.open(shown)
        check(player.seed?.id == shown.id, "a revealed seed opens")
    }

    func testTheFallbackToTheOldReadIsOnlyForAMissingFunction() async throws {
        let missing = try await PostgRESTBackend.preferringFunnel({ () -> String in
            throw BackendError.constraint(code: "PGRST202", message: "")
        }, legacy: { "old" })
        check(missing.value == "old" && missing.lacksFunnel, "no 036: the old read answers, and v3 is not asked again")
        let fine = try await PostgRESTBackend.preferringFunnel({ "v3" }, legacy: { "old" })
        check(fine.value == "v3" && !fine.lacksFunnel, "with 036 the funnel answers")
        do {
            _ = try await PostgRESTBackend.preferringFunnel({ () -> String in
                throw BackendError.constraint(code: "MW430", message: "")
            }, legacy: { "old" })
            XCTFail("a refusal must not fall back")
        } catch BackendError.constraint(let code, _) {
            check(code == "MW430", "a refusal is the funnel's own")
        }
    }

    func testTheDemoWorldRevealsOnlyInsideTheRingAndRemembers() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("funnel-\(UUID().uuidString).json")
        let backend = MockBackend(fileURL: file)
        await backend.bootstrap(around: home, places: [])
        let viewer = backend.currentUserID
        let mysteries = try await backend.nearbySeeds(around: home, radius: GameRules.discoveryRadius)
            .filter { $0.visibility(viewer: viewer) == .mystery }
        let target = try XCTUnwrap(mysteries.first)
        do {
            _ = try await backend.revealSeed(target.id, at: home)
            XCTFail("revealed from outside the ring")
        } catch BackendError.constraint(let code, _) {
            check(code == "MW460", "outside 50 m is refused")
        }
        let revealed = try await backend.revealSeed(target.id, at: target.coordinate)
        check(revealed.isRevealedToMe && !revealed.isTrackWithheld, "inside the ring it reveals with its song")
        let again = try await backend.nearbySeeds(around: home, radius: GameRules.discoveryRadius)
        check(again.first { $0.id == target.id }?.isRevealedToMe == true, "and stays revealed from afar")
    }

    // MARK: - Reveal wave

    private func revealChange(_ count: Int, mode: MarkerLifecycle.Mode = .full) -> ([Seed], [UUID: MarkerBeat]) {
        let old = (0..<count).map { seed(north: Double(count - $0) * 7) }
        let new = old.map { mystery -> Seed in
            var shown = mystery
            shown.track = MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "T", artistName: "A")
            shown.isRevealedToMe = true
            return shown
        }
        let beats = MarkerLifecycle.beats(for: .init(old: old, new: new, origin: home, viewer: me, now: now, mode: mode))
        return (old.sorted { $0.distance(from: home) < $1.distance(from: home) }, beats)
    }

    func testRevealsTurnNearestFirst90msApartFiveAtMostTheRestFadeAt450() {
        let (nearestFirst, beats) = revealChange(7)
        for (index, seed) in nearestFirst.prefix(5).enumerated() {
            XCTAssertEqual(beats[seed.id]?.kind, .reveal)
            XCTAssertEqual(beats[seed.id]?.delay ?? -1, Double(index) * 0.09, accuracy: 1e-9)
        }
        for seed in nearestFirst.dropFirst(5) {
            XCTAssertEqual(beats[seed.id]?.kind, .revealFade)
            XCTAssertEqual(beats[seed.id]?.delay ?? -1, 0.45, accuracy: 1e-9)
        }
        let cues = beats.values.compactMap { MarkerHaptic.cue(for: $0, plantHaptic: false) }
        check(cues.count == 1 && cues[0].haptic == .reveal, "one haptic for the whole wave")
        XCTAssertEqual(cues.first?.after ?? -1, 0.2, accuracy: 1e-9, "at the first face's edge-on")
    }

    func testReduceMotionCrossFadesEveryRevealAndKeepsTheHaptic() {
        let (_, beats) = revealChange(7, mode: .reduced)
        check(beats.values.allSatisfy { $0.kind == .reveal && $0.isReduced && $0.delay == 0 && $0.duration == 0.2 },
              "a 200 ms cross-fade, all together")
        check(beats.values.compactMap { MarkerHaptic.cue(for: $0, plantHaptic: false) }.count == 1,
              "the haptic stays: it is information")
    }

    func testTheRevealFramesFollowTheStoryboard() {
        func frame(_ time: Double) -> MarkerBeatFrame {
            MarkerBeatFrame(MarkerBeat(kind: .reveal, start: now), at: now.addingTimeInterval(time))
        }
        XCTAssertEqual(frame(0.1).scale, 0.94, accuracy: 1e-6)
        XCTAssertEqual(frame(0.2).face?.mysteryScaleX ?? -1, 0, accuracy: 1e-6, "edge-on at 200 ms")
        XCTAssertEqual(frame(0.2).face?.artworkScaleX ?? -1, 0, accuracy: 1e-6)
        let peak = stride(from: 0.2, through: 0.56, by: 0.005).map { frame($0).scale }.max() ?? 0
        XCTAssertEqual(peak, 1.04, accuracy: 0.005)
        XCTAssertEqual(frame(0.56).face?.artworkScaleX ?? -1, 1, accuracy: 0.02)
        check(frame(0.05).ringOpacity <= 0.3, "the planting ring at half strength")
        let reduced = MarkerBeatFrame(MarkerBeat(kind: .reveal, start: now, isReduced: true), at: now.addingTimeInterval(0.1))
        check(reduced.scale == 1 && reduced.face?.mysteryScaleX == 1 && abs((reduced.face?.mysteryOpacity ?? 0) - 0.5) < 1e-6,
              "Reduce Motion: no scale, no turn, half faded at 100 ms")
    }

    // MARK: - Clusters

    func testAClusterShowsARevealedFaceIfItHasOneElseTheNewest() {
        let newest = seed(north: 1, age: 60), older = seed(north: 2, age: 7_200)
        let shown = seed(north: 3, revealed: true, age: 86_000)
        let mixed = SeedClustering.cluster([newest, older, shown], thresholdMeters: 50)
        check(mixed.count == 1 && mixed[0].representative.id == shown.id && mixed[0].seeds.count == 3,
              "a revealed seed is the face; the count is the total")
        let mysteries = SeedClustering.cluster([older, newest], thresholdMeters: 50)
        check(mysteries[0].representative.id == newest.id, "all mysteries: the newest")
    }

    func testARevealInsideAClusterTurnsTheFaceOnlyIfItIsTheFace() throws {
        let (nearestFirst, beats) = revealChange(2)
        let one = [nearestFirst[0].id: try XCTUnwrap(beats[nearestFirst[0].id])]
        let other = SeedCluster(seeds: nearestFirst.reversed(), coordinate: home)
        XCTAssertEqual(MarkerLifecycle.clusterBeat(other, beats: one)?.kind, .countPulse,
                       "another seed revealing pulses the count")
        let face = SeedCluster(seeds: nearestFirst, coordinate: home)
        XCTAssertEqual(MarkerLifecycle.clusterBeat(face, beats: one)?.kind, .reveal, "the face itself turns")
    }

    // MARK: - Fixtures

    private func row(revealed: Bool?) throws -> PostgRESTBackend.SeedRow {
        let flag = revealed.map { $0 ? "true" : "false" } ?? "null"
        let song = revealed == false
            ? #""provider":null,"provider_track_id":null,"track_name":null,"artist_name":null,"album_art_url":null,"preview_url":null,"message":null"#
            : #""provider":"preview_catalog","provider_track_id":"1","track_name":"Holocene","artist_name":"Bon Iver","message":"hi""#
        let json = """
        {"id":"\(UUID().uuidString)","user_id":"\(UUID().uuidString)",\(song),
         "lat":43.66,"lng":-79.38,"created_at":"2026-10-01T12:00:00Z","expires_at":"2026-10-08T12:00:00Z",
         "pick_ups":2,"like_count":1,"comment_count":0,"collected_by_me":false,"liked_by_me":false,
         "planter_marker_skin":"metallic-gold","planter_marker_shape":"circle","is_revealed":\(flag)}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PostgRESTBackend.SeedRow.self, from: Data(json.utf8))
    }
}
