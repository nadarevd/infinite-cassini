#if DEBUG
import Foundation
import UIKit
import CoreLocation

/// Fully working local backend: persists to a JSON file, seeds a believable
/// demo world around your first GPS fix, and mirrors every behaviour the real
/// backend will have. Lets you play the whole core loop on a phone with zero
/// accounts, keys, or servers.
@MainActor
final class MockBackend: MeadowBackend {

    // MARK: - Storage

    private struct Database: Codable {
        var me: UserProfile
        var profiles: [UserProfile]
        var seeds: [Seed]
        var comments: [SeedComment]
        var myCollections: [UUID: Date] = [:]
        var myLikes: Set<UUID> = []
        var likeEvents: [Date] = []
        var myFollows: Set<UUID> = []
        /// People who follow you. Empty until the real graph exists — an
        /// invented follower is worse than an honest zero.
        var myFollowers: Set<UUID> = []
        var posts: [StoredPost] = []
        var myBlocks: Set<UUID> = []
        var myMutes: Set<UUID> = []
        /// Reported subject ids, so reported content leaves the mock's feeds
        /// the way the server's views take it out of the real one.
        var myReports: Set<UUID> = []
        var myReposts: Set<UUID> = []
        /// When each of those happened, so a repost can sit in a wall at the
        /// moment it was passed on rather than at the post's own date.
        var myRepostDates: [UUID: Date] = [:]
        var repostCounts: [UUID: Int] = [:]
        /// Each person's pinned post, author id to activity id (023's
        /// `profiles.pinned_activity_id`).
        var pinnedPosts: [UUID: UUID] = [:]
        /// Your inbox. Collapsed rows, so this grows with the number of
        /// things that happen *to* you rather than with the number of events.
        var notifications: [MeadowNotification] = []
        /// Your quest XP, claims and skins (028's ledger, kept locally).
        var questLedger = QuestLedger()
        /// Meadow+ in the demo world: nil is the founding default.
        var plus: PlusMembership?
        var plusShowBadges = true
        var worldSeeded = false
        /// Skins granted beyond the free ones (029's `user_marker_skins`).
        var myMarkerSkins: Set<MarkerSkin> = []
        /// Earned nameplates (`user_nameplates`); free ones are everybody's.
        var myNameplates: Set<String> = []
        /// Seeds you revealed (036's `seed_reveals`): they keep their song at any distance.
        var myReveals: Set<UUID> = []
        // Growth attribution (037), kept the way the server does.
        var signupSource: HeardFrom?
        var referredBy: UUID?

        init(me: UserProfile, profiles: [UserProfile], seeds: [Seed], comments: [SeedComment]) {
            self.me = me
            self.profiles = profiles
            self.seeds = seeds
            self.comments = comments
        }

        /// Tolerant decoding, for the same reason `AppModel.Settings` has one:
        /// the synthesised initialiser throws on a missing key even where a
        /// default exists, so adding a single field silently reseeds the whole
        /// demo world on the next launch.
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
                (try? container.decodeIfPresent(T.self, forKey: key)).flatMap { $0 } ?? fallback
            }
            me            = try container.decode(UserProfile.self, forKey: .me)
            profiles      = value(.profiles, [])
            seeds         = value(.seeds, [])
            comments      = value(.comments, [])
            myCollections = value(.myCollections, [:])
            myLikes       = value(.myLikes, [])
            likeEvents    = value(.likeEvents, [])
            myFollows     = value(.myFollows, [])
            myFollowers   = value(.myFollowers, [])
            posts         = value(.posts, [])
            myBlocks      = value(.myBlocks, [])
            myMutes       = value(.myMutes, [])
            myReports     = value(.myReports, [])
            myReposts     = value(.myReposts, [])
            myRepostDates = value(.myRepostDates, [:])
            repostCounts  = value(.repostCounts, [:])
            pinnedPosts   = value(.pinnedPosts, [:])
            notifications = value(.notifications, [])
            questLedger   = value(.questLedger, QuestLedger())
            plus          = value(.plus, nil)
            plusShowBadges = value(.plusShowBadges, true)
            worldSeeded   = value(.worldSeeded, false)
            myMarkerSkins = value(.myMarkerSkins, [])
            myNameplates  = value(.myNameplates, [])
            myReveals     = value(.myReveals, [])
            signupSource  = value(.signupSource, nil)
            referredBy    = value(.referredBy, nil)
        }
    }

    /// A written post. Stored separately from seeds because a post is authored,
    /// not planted — it has no lifetime, and its place is where it was written
    /// rather than where anything can be collected.
    struct StoredPost: Codable, Identifiable {
        var id: UUID
        var authorID: UUID
        var body: String
        var seedID: UUID?
        var createdAt: Date
        var likes: Int = 0
        var comments: Int = 0
        /// A written post had no location at all, which meant it could not
        /// belong to any room. Both are optional: a post written with no fix
        /// still sends, it just has no room until one is known.
        var latitude: Double?
        var longitude: Double?
        var placeIDs: [String] = []
        var placeName: String?
        /// Attachments, stored flat so the whole post round-trips as one row.
        var media: [StoredMedia] = []
    }

    struct StoredMedia: Codable, Identifiable {
        var id: UUID
        var kind: String
        var url: URL
        var aspectRatio: Double
        /// The movie behind a video's poster. Missing from saves written
        /// before videos were kept, which then decode without one.
        var videoURL: URL?
    }

    private var db: Database
    /// Repeat-song threads, in memory only: the saved demo database has no
    /// place for them, and a thread that resets on relaunch is fine for a demo.
    private var repeatComments: [String: [SeedComment]] = [:]
    private let fileURL: URL

    var currentUserID: UUID { db.me.id }

    /// You, the seeded personas, and the wider crowd. The crowd is generated,
    /// not persisted, so it stays out of the on-disk database.
    ///
    /// You are in here too. Leaving yourself out looked harmless and was not:
    /// the activity stream resolves each row's author through this table and
    /// drops the ones it cannot find, so every post you wrote and every seed
    /// you planted vanished from the feed and from your own profile.
    private var allProfiles: [UserProfile] { [db.me] + db.profiles + [MockFixtures.meadowCurator] + MockFixtures.crowd }

    /// Everyone but you — for follow lists and suggestions.
    private var otherProfiles: [UserProfile] { db.profiles + MockFixtures.crowd }

    /// `fileURL` is for tests, so they never write into the demo world on the device.
    init(fileURL: URL? = nil) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        self.fileURL = fileURL ?? support.appendingPathComponent("meadow-mock.json")

        if let data = try? Data(contentsOf: self.fileURL),
           let loaded = try? JSONDecoder().decode(Database.self, from: data) {
            db = loaded
        } else {
            db = Database(
                me: UserProfile(
                    id: UUID(),
                    handle: "wanderer",
                    displayName: "Wanderer",
                    bio: "Just planted my first seed 🌱",
                    avatarURL: MockFixtures.demoPhoto("1534528741775-53994a69daeb", width: 320),
                    markerSkin: .matte,
                    joinedAt: .now),
                profiles: MockFixtures.personas,
                seeds: [],
                comments: [])
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(db) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: - Bootstrap / demo world

    func bootstrap(around coordinate: CLLocationCoordinate2D?, places: [Place]) async {
        guard !db.worldSeeded else { return }
        let anchor = coordinate ?? MockFixtures.torontoAnchor
        await scatterWorld(around: anchor, places: places)
        seedConversation(places: places)
        seedSampleInbox(places: places)
        db.worldSeeded = true
        save()
    }

    /// Dev tool: re-plant the demo seeds around a coordinate (e.g. after
    /// moving cities, or to refresh expired demo seeds).
    func rescatter(around coordinate: CLLocationCoordinate2D, places: [Place] = []) async {
        db.seeds.removeAll { $0.planterID != db.me.id }
        db.comments.removeAll { comment in
            !db.seeds.contains(where: { $0.id == comment.seedID })
        }
        await scatterWorld(around: coordinate, places: places)
        save()
    }

    private func scatterWorld(around anchor: CLLocationCoordinate2D, places: [Place]) async {
        let catalog = ITunesCatalog()

        let blueprints = MockFixtures.nearbyBlueprints + MockFixtures.curatedBlueprints
        // Resolve blueprint queries against the live preview catalog so demo
        // seeds have real artwork + playable previews. Fall back gracefully.
        var resolved: [Int: MusicTrack] = [:]
        await withTaskGroup(of: (Int, MusicTrack?).self) { group in
            for (index, blueprint) in blueprints.enumerated() {
                group.addTask {
                    let track = try? await catalog.search(blueprint.query, limit: 1).first
                    return (index, track)
                }
            }
            for await (index, track) in group {
                resolved[index] = track
            }
        }

        var newSeeds: [Seed] = []
        for (index, blueprint) in blueprints.enumerated() {
            let planterID = index < MockFixtures.nearbyBlueprints.count
                ? MockFixtures.personas[blueprint.personaIndex].id
                : MockFixtures.meadowCurator.id
            let coordinate = MockFixtures.offset(anchor, east: blueprint.offsetMeters.east, north: blueprint.offsetMeters.north)
            let created = Date.now.addingTimeInterval(-blueprint.ageHours * 3600)
            let seed = Seed(
                id: UUID(),
                planterID: planterID,
                track: resolved[index] ?? MockFixtures.fallbackTrack(for: blueprint),
                message: blueprint.message,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                createdAt: created,
                expiresAt: created.addingTimeInterval(GameRules.freeSeedLifetime * 2),
                pickUpCount: blueprint.pickUps,
                likeCount: blueprint.likes,
                placeIDs: places.map(\.id),
                placeName: places.first?.name)
            newSeeds.append(seed)
        }
        db.seeds.append(contentsOf: newSeeds)
        let anonymous = MockFixtures.anonymousCollectedSeed(near: anchor)
        db.seeds.append(anonymous)
        db.myCollections[anonymous.id] = anonymous.createdAt.addingTimeInterval(3600)

        // Sprinkle comments on the three busiest demo seeds.
        for seed in newSeeds.sorted(by: { $0.pickUpCount > $1.pickUpCount }).prefix(3) {
            for (offset, template) in MockFixtures.commentTemplates.shuffled().prefix(2).enumerated() {
                let persona = MockFixtures.personas[template.personaIndex]
                db.comments.append(SeedComment(
                    id: UUID(),
                    seedID: seed.id,
                    authorID: persona.id,
                    authorHandle: persona.handle,
                    authorDisplayName: persona.displayName,
                    authorAvatarURL: persona.avatarURL,
                    text: template.text,
                    createdAt: seed.createdAt.addingTimeInterval(Double(offset + 1) * 1800)))
            }
        }
        recountComments()
    }

    /// Comments are keyed by activity id, and a planted seed's activity id is
    /// the seed's own — so one table serves replies to a seed and replies to a
    /// written post without either knowing about the other.
    private func recountComments() {
        for index in db.seeds.indices {
            let id = db.seeds[index].id
            db.seeds[index].commentCount = db.comments.filter { $0.seedID == id }.count
        }
        for index in db.posts.indices {
            let id = db.posts[index].id
            db.posts[index].comments = db.comments.filter { $0.seedID == id }.count
        }
    }

    /// What `seed_cards` sends (040): decorated, and without its song unless
    /// you planted, collected or revealed it.
    private func card(_ seed: Seed) -> Seed {
        let seed = decorated(seed)
        return seed.isRevealedToMe ? seed : seed.withholdingTrack()
    }

    /// Adds the current user's relationship flags before handing a seed to the UI.
    private func decorated(_ seed: Seed) -> Seed {
        var seed = seed
        seed.isCollectedByMe = db.myCollections[seed.id] != nil
        seed.isLikedByMe = db.myLikes.contains(seed.id)
        seed.collectedAt = db.myCollections[seed.id]
        seed.isRevealedToMe = seed.isCollectedByMe || seed.planterID == db.me.id || db.myReveals.contains(seed.id)
        // Resolved from the planter, the way the server's join does it, so a
        // skin chosen now applies to seeds already planted.
        let planter = allProfiles.first { $0.id == seed.planterID }
        seed.planterMarkerSkin = planter?.markerSkin ?? .matte
        seed.planterMarkerShape = planter?.markerShape ?? .circle
        seed.planterIsCurator = planter?.isCurator ?? false
        seed.planterIsOfficial = planter?.isOfficial ?? false
        // `MEADOW_SEED_PLACE=<name>` names unnamed seeds, for Now Playing
        // shots on a simulator with no place lookup.
        if seed.placeName == nil, let place = ProcessInfo.processInfo.environment["MEADOW_SEED_PLACE"] {
            seed.placeName = place
        }
        return seed
    }

    // MARK: - Seeds

    func nearbySeeds(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [Seed] {
        #if DEBUG
        // The compass scene is an empty map with a seed further out.
        if Autopilot.scene == .compass { return [] }
        #endif
        // What `nearby_seeds_v3` does on the server (036): the 300 nearest,
        // a seed within the reveal ring revealed and remembered on the way
        // out, and an unrevealed one without its song.
        let near = db.seeds
            // Anonymous seeds live on only in collectors' gardens, never on
            // the map, exactly as the server's `nearby_seeds` filters them.
            .filter { $0.planterID != nil && !$0.isExpired() && $0.distance(from: coordinate) <= radius && !isHidden($0) }
            .sorted { $0.distance(from: coordinate) < $1.distance(from: coordinate) }
            .prefix(300)
        let inRing = near.filter { $0.distance(from: coordinate) <= GameRules.revealRadius }.map(\.id)
        if !db.myReveals.isSuperset(of: inRing) {
            db.myReveals.formUnion(inRing)
            save()
        }
        return near.map(decorated).map { $0.isRevealedToMe ? $0 : $0.withholdingTrack() }
    }

    func revealSeed(_ id: UUID, at coordinate: CLLocationCoordinate2D) async throws -> Seed {
        guard let seed = db.seeds.first(where: { $0.id == id && !isHidden($0) }) else { throw BackendError.notFound }
        // `reveal_seed` returns a seed already revealed from any distance.
        if !decorated(seed).isRevealedToMe {
            guard seed.distance(from: coordinate) <= GameRules.revealRadius else {
                throw BackendError.constraint(code: "MW460", message: "Get closer to see what's planted.")
            }
            db.myReveals.insert(id)
            save()
        }
        return decorated(seed)
    }

    #if DEBUG
    /// Every demo seed a mystery again, so the funnel scene plays the same each take.
    func debugForgetReveals() {
        db.myReveals = []
        save()
    }
    #endif

    func gardenSeeds() async throws -> (planted: [Seed], collected: [Seed]) {
        let planted = db.seeds
            .filter { $0.planterID == db.me.id }
            .map(decorated)
            .sorted { $0.createdAt > $1.createdAt }
        let collected = db.seeds
            .filter { db.myCollections[$0.id] != nil }
            .map(decorated)
            .sorted { ($0.collectedAt ?? .distantPast) > ($1.collectedAt ?? .distantPast) }
        return (planted, collected)
    }

    func plantSeed(track: MusicTrack, message: String?, at location: WriteLocation, lifetime: TimeInterval) async throws -> Seed {
        let coordinate = CLLocationCoordinate2D(latitude: location.latitude,
                                                longitude: location.longitude)
        // Small random offset (~5m) so stacked seeds don't overlap exactly.
        let jittered = MockFixtures.offset(coordinate,
                                           east: Double.random(in: -5...5),
                                           north: Double.random(in: -5...5))
        let seed = Seed(
            id: UUID(),
            planterID: db.me.id,
            track: track,
            message: message?.isEmpty == true ? nil : message,
            latitude: jittered.latitude,
            longitude: jittered.longitude,
            createdAt: .now,
            expiresAt: Date.now.addingTimeInterval(lifetime),
            placeIDs: location.placeIDs,
            placeName: location.placeName)
        db.seeds.append(seed)
        save()
        return decorated(seed)
    }

    /// 027's rules, so the demo world refuses what the server would.
    func unplantSeed(id: UUID) async throws {
        guard let index = db.seeds.firstIndex(where: { $0.id == id && $0.planterID == db.me.id }) else {
            throw BackendError.constraint(code: "MW008", message: "That seed is not yours to undo.")
        }
        let seed = db.seeds[index]
        guard Date.now.timeIntervalSince(seed.createdAt) < GameRules.undoPlantWindow else {
            throw BackendError.constraint(code: "MW009", message: "It is too late to undo this seed.")
        }
        guard seed.pickUpCount == 0 else {
            throw BackendError.constraint(code: "MW010", message: "Someone has already collected this seed.")
        }
        db.seeds.remove(at: index)
        db.comments.removeAll { $0.seedID == id }
        db.myLikes.remove(id)
        db.notifications.removeAll { $0.subject.seedID == id }
        if db.pinnedPosts[db.me.id] == id { db.pinnedPosts[db.me.id] = nil }
        save()
    }

    func collect(seedID: UUID, at coordinate: CLLocationCoordinate2D) async throws -> CollectResult {
        guard let index = db.seeds.firstIndex(where: { $0.id == seedID }) else {
            throw BackendError.notFound
        }
        // The same rule the client uses, from the same function, in the same
        // order. A fake server that disagrees with the app about *why* a
        // collect failed teaches us the wrong thing in exactly the cases we
        // are least likely to test against the real one. Distance included:
        // `collect_seed` checks the reported position too.
        switch decorated(db.seeds[index]).reach(from: coordinate, viewer: db.me.id) {
        case .alreadyCollected: return .alreadyCollected
        case .ownSeed:          return .ownSeed
        case .expired:          return .expired
        case .tooFar:           return .tooFar
        case .locationUnknown:  return .locationUnknown
        case .collectable:      break
        }

        db.myCollections[seedID] = .now
        db.seeds[index].pickUpCount += 1
        save()
        return .collected
    }

    func seed(_ id: UUID) async throws -> Seed {
        guard let seed = db.seeds.first(where: { $0.id == id }) else {
            throw BackendError.notFound
        }
        return card(seed)
    }

    func plantingAllowance() async throws -> PlantingAllowance {
        let weekStart = QuestFactory.currentWeekStart
        let used = db.seeds.filter { $0.planterID == db.me.id && $0.createdAt >= weekStart }.count
        // Mirrors 026: the server answers a null limit while planting is unlimited.
        return PlantingAllowance(used: used,
                                 weeklyLimit: GameRules.weeklyPlantingLimitEnabled ? GameRules.freeWeeklyDropLimit : nil)
    }

    /// What `nearest_seed` answers (021): the closest seed you could still
    /// go and collect, hidden ones excluded, coarsened by the same rules.
    func nearestSeed(to coordinate: CLLocationCoordinate2D) async throws -> NearestSeed? {
        #if DEBUG
        if Autopilot.scene == .compass { return Autopilot.compassNearest(from: coordinate) }
        #endif
        let nearest = db.seeds
            .filter { $0.planterID != nil && $0.planterID != db.me.id && !$0.isExpired()
                      && db.myCollections[$0.id] == nil && !isHidden($0) }
            .map { (seed: $0, metres: $0.distance(from: coordinate)) }
            .min { $0.metres < $1.metres }
        return nearest.map {
            var answer = NearestSeed.coarsened(metres: $0.metres,
                                               azimuth: CompassPoint.azimuth(from: coordinate, to: $0.seed.coordinate))
            // 033: the area, unless the seed is collectable already.
            if $0.metres > GameRules.collectRadius { answer.area = SeedArea.cell(containing: $0.seed.coordinate) }
            return answer
        }
    }

    /// What `seed_areas` answers (034), over the same seeds `nearest_seed`
    /// would point at.
    func seedAreas(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [SeedArea] {
        let findable = db.seeds.filter { $0.planterID != nil && $0.planterID != db.me.id && !$0.isExpired()
                                         && db.myCollections[$0.id] == nil && !isHidden($0) }
        return RustlePatches.cells(of: findable.map(\.coordinate), around: coordinate, radius: radius)
    }

    // MARK: - Social

    func setLiked(_ liked: Bool, seedID: UUID) async throws {
        guard db.seeds.contains(where: { $0.id == seedID }) else {
            throw BackendError.notFound
        }
        applyLike(liked, to: seedID)
    }

    func setLiked(_ liked: Bool, activityID: UUID) async throws {
        applyLike(liked, to: activityID)
    }

    func reactors(of postID: UUID, kind: PostReaction, before: Date?, limit: Int) async throws -> [PostReactor] { [] }

    /// Quotes live for the session in the demo world.
    private var demoQuotes: [UUID: UUID] = [:]

    func setQuote(postID: UUID, quotedID: UUID) async throws {
        demoQuotes[postID] = quotedID
    }

    func quotes(for postIDs: [UUID]) async throws -> [UUID: QuotedPost] { [:] }

    /// The demo world counts nothing: there is nobody else in it to look.
    func recordViews(posts: [UUID], comments: [UUID]) async throws {}
    func viewCounts(posts: [UUID]) async throws -> [UUID: Int] { [:] }

    func setLiked(_ liked: Bool, commentID: UUID) async throws {
        guard let index = db.comments.firstIndex(where: { $0.id == commentID }) else {
            throw BackendError.notFound
        }
        guard db.comments[index].isLikedByMe != liked else { return }
        db.comments[index].isLikedByMe = liked
        db.comments[index].likeCount = max(0, (db.comments[index].likeCount ?? 0) + (liked ? 1 : -1))
    }

    /// One store of likes, keyed by activity id — and a planted seed's activity
    /// id is the seed's own, so liking from the feed and liking from the seed
    /// sheet are the same row rather than two that drift apart.
    private func applyLike(_ liked: Bool, to id: UUID) {
        guard db.myLikes.contains(id) != liked else { return }
        if liked {
            db.myLikes.insert(id)
            db.likeEvents.append(.now)
        } else {
            db.myLikes.remove(id)
        }

        let delta = liked ? 1 : -1
        if let index = db.seeds.firstIndex(where: { $0.id == id }) {
            db.seeds[index].likeCount = max(0, db.seeds[index].likeCount + delta)
        }
        if let index = db.posts.firstIndex(where: { $0.id == id }) {
            db.posts[index].likes = max(0, db.posts[index].likes + delta)
        }
        save()
    }

    func comments(for seedID: UUID) async throws -> [SeedComment] {
        db.comments.filter { $0.seedID == seedID }.sorted { $0.createdAt < $1.createdAt }
            .map { comment in
                var comment = comment
                comment.likeCount = comment.likeCount ?? 0
                return comment
            }
    }

    func addComment(_ text: String, to seedID: UUID, replyingTo reply: CommentReply?) async throws -> SeedComment {
        var comment = SeedComment(
            id: UUID(),
            seedID: seedID,
            authorID: db.me.id,
            authorHandle: db.me.handle,
            authorDisplayName: db.me.displayName,
            authorAvatarURL: db.me.avatarURL,
            text: text,
            createdAt: Date(),
            authorIsCurator: db.me.isCurator,
            authorIsOfficial: db.me.isOfficial)
        switch reply {
        case .note(let planter):
            comment.replyToUserID = planter
            comment.replyToHandle = db.profiles.first { $0.id == planter }?.handle
        case .comment(let parent):
            comment.replyToCommentID = parent.id
            comment.replyToUserID = parent.authorID
            comment.replyToHandle = parent.authorHandle
        case nil: break
        }
        db.comments.append(comment)
        recountComments()
        save()
        return comment
    }

    func comments(on repeatSong: RepeatSong) async throws -> [SeedComment] {
        repeatComments[repeatSong.id] ?? []
    }

    func addComment(_ text: String, on repeatSong: RepeatSong) async throws -> SeedComment {
        let comment = SeedComment(
            id: UUID(), seedID: repeatSong.owner.id, authorID: db.me.id,
            authorHandle: db.me.handle, authorDisplayName: db.me.displayName,
            authorAvatarURL: db.me.avatarURL, text: text, createdAt: Date(),
            authorIsCurator: db.me.isCurator, authorIsOfficial: db.me.isOfficial)
        repeatComments[repeatSong.id, default: []].append(comment)
        return comment
    }

    func likesGivenThisWeek() async throws -> Int {
        let weekStart = QuestFactory.currentWeekStart
        return db.likeEvents.filter { $0 >= weekStart }.count
    }

    // MARK: - Feed

    /// Seeds and posts merged into one stream, newest first.
    ///
    /// The cursor is the ISO timestamp of the last row handed out — exactly
    /// what the Postgres version will do (`created_at < cursor`, indexed), so
    /// swapping the implementation changes no client code.
    func activityFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int) async throws -> ActivityPage {
        let formatter = ISO8601DateFormatter()
        let byID = Dictionary(allProfiles.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        var stream = db.seeds.compactMap { seed -> Activity? in
            guard let planterID = seed.planterID, let author = byID[planterID] else { return nil }
            return activity(id: seed.id, author: author, at: seed.createdAt,
                            payload: .planted(card(seed)), place: seed.placeName,
                            likes: seed.likeCount, comments: seed.commentCount)
        }

        stream += db.posts.compactMap { post -> Activity? in
            guard let author = byID[post.authorID] else { return nil }
            let seed = post.seedID.flatMap { id in db.seeds.first { $0.id == id } }.map(card)
            return activity(id: post.id, author: author, at: post.createdAt,
                            payload: .text(body: post.body, media: post.media.map(Self.media), seed: seed),
                            place: post.placeName,
                            likes: post.likes, comments: post.comments)
        }

        // A membership test on the stamped chain, which is what makes scoping
        // to a city cost the same as scoping to a street. Rows stamped before
        // rooms existed carry an empty chain and belong nowhere — they show in
        // Everyone and in Following, and that is the honest answer.
        if scope == .place, let place {
            let inRoom = Set(db.seeds.filter { $0.placeIDs.contains(place.id) }.map(\.id))
                .union(db.posts.filter { $0.placeIDs.contains(place.id) }.map(\.id))
            stream = stream.filter { inRoom.contains($0.id) }
        }

        // Following means people you follow, plus yourself — a feed that hides
        // your own posts reads as though they failed to send.
        if scope == .following {
            let visible = db.myFollows.union([db.me.id])
            stream = stream.filter { visible.contains($0.actor.id) }
        }

        // Last, and on every scope: the server filters in the view, so nothing
        // downstream of this — the profile lanes, search, the counts — ever
        // sees a blocked person. Filtering per screen is how one forgotten
        // screen leaks the content the block was for.
        stream = stream.filter { !isHidden($0) }

        stream.sort { $0.createdAt > $1.createdAt }
        if let cursor, let mark = formatter.date(from: cursor) {
            stream = stream.filter { $0.createdAt < mark }
        }

        let page = Array(stream.prefix(limit))
        let next = page.count == limit ? page.last.map { formatter.string(from: $0.createdAt) } : nil
        return ActivityPage(items: page, nextCursor: next)
    }

    /// The server's posts-only filter (055) over the whole stream, then the
    /// same cursor, so a page is always `limit` posts when that many exist.
    func postsFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int) async throws -> ActivityPage {
        let formatter = ISO8601DateFormatter()
        var stream = try await activityFeed(scope: scope, place: place, after: nil, limit: .max).items
            .filter(\.isFeedPost)
        if let cursor, let mark = formatter.date(from: cursor) {
            stream = stream.filter { $0.createdAt < mark }
        }
        let page = Array(stream.prefix(limit))
        let next = page.count == limit ? page.last.map { formatter.string(from: $0.createdAt) } : nil
        return ActivityPage(items: page, nextCursor: next)
    }

    private func activity(id: UUID, author: UserProfile, at date: Date,
                          payload: Activity.Payload, place: String? = nil,
                          likes: Int, comments: Int) -> Activity {
        var actor = author.actor
        if author.id == db.me.id, db.questLedger.showBadge {
            actor.badgeTier = RankTier.forLevel(QuestLevels.level(forXP: db.questLedger.xp))
        }
        return Activity(
            id: id,
            actor: actor,
            createdAt: date,
            payload: payload,
            counts: .init(likes: likes, comments: comments,
                          reposts: db.repostCounts[id] ?? 0),
            placeName: place,
            isLikedByMe: db.myLikes.contains(id),
            isRepostedByMe: db.myReposts.contains(id),
            isPinned: db.pinnedPosts[author.id] == id)
    }

    /// A handful of written posts so the feed opens on a conversation rather
    /// than a list of plantings.
    ///
    /// Pictures are real photos hotlinked rather than bundled: the point is to
    /// exercise the one, two, three and four-up grids and the video and GIF
    /// badges with something that looks like a real post, without shipping
    /// megabytes of stock photos inside the app.
    private func seedConversation(places: [Place]) {
        let voices = allProfiles.filter { $0.id != db.me.id }.prefix(6)
        guard !voices.isEmpty else { return }

        let scripts: [(String, Int, PostMedia.Kind)] = [
            // Bare and https links, so the demo feed shows link detection.
            ("Tonight's busker lineup by the water is up at waterfrontsessions.ca/tonight. Go early.", 0, .photo),
            ("Left something on the bench by the water.\n\nIf you find it, it's yours.", 1, .photo),
            ("Three hours of walking and the only thing I collected was sunburn. Worth it.", 2, .photo),
            ("The stretch under the bridge has turned into a whole genre of its own", 4, .photo),
            ("Someone planted a 40-second field recording of rain and I have not stopped thinking about it", 0, .photo),
            ("caught the exact moment the busker started", 1, .video),
            ("my reaction to finding a seed I already had", 1, .gif),
        ]

        for (index, script) in scripts.enumerated() {
            let author = Array(voices)[index % voices.count]
            let media = (0..<script.1).map { slot in
                Self.demoMedia(kind: slot == 0 ? script.2 : .photo, seed: index * 10 + slot)
            }
            db.posts.append(StoredPost(
                id: UUID(),
                authorID: author.id,
                body: script.0,
                seedID: nil,
                createdAt: Date().addingTimeInterval(-Double(index + 1) * 5_400),
                likes: (3 ... 90).randomElement() ?? 12,
                comments: (0 ... 14).randomElement() ?? 2,
                placeIDs: places.map(\.id),
                placeName: places.first?.name,
                media: media))
        }
        seedMeadowPosts(places: places)
    }

    /// Meadow's own account speaks too, with an older welcome pinned above a
    /// newer post, so the demo world shows the official and curator badges
    /// side by side and a pinned post that is not simply the newest one.
    private func seedMeadowPosts(places: [Place]) {
        let meadow = MockFixtures.meadowCurator.id
        let lines = [
            ("Welcome to Meadow. Songs are planted around the city: walk to one and it's yours to keep. "
             + "Our picks are downtown.", 3.0),
            ("New this week: ten seeds along the waterfront. Bring headphones.", 0.5)
        ]
        var welcome: UUID?
        for (body, days) in lines {
            let id = UUID()
            welcome = welcome ?? id
            db.posts.append(StoredPost(
                id: id, authorID: meadow, body: body, seedID: nil,
                createdAt: Date().addingTimeInterval(-days * 86_400),
                likes: Int(days * 40), comments: 0,
                placeIDs: places.map(\.id), placeName: places.first?.name))
        }
        // By id: the conversation above can give Meadow a post of its own too.
        db.pinnedPosts[meadow] = welcome
    }

    /// One real photograph from the demo set, cropped to the same one-of-three
    /// portrait rhythm the generated pictures used so every grid layout shows.
    private static func demoMedia(kind: PostMedia.Kind, seed: Int) -> StoredMedia {
        let photos = MockFixtures.postPhotos
        let id = photos[(seed + seed / 10) % photos.count]
        let portrait = seed.isMultiple(of: 3)
        return StoredMedia(id: UUID(), kind: kind.rawValue,
                           url: MockFixtures.demoPhoto(id, width: 900, height: portrait ? 1200 : 600),
                           aspectRatio: portrait ? 0.75 : 1.5)
    }

    private static func media(_ stored: StoredMedia) -> PostMedia {
        PostMedia(id: stored.id,
                  kind: PostMedia.Kind(rawValue: stored.kind) ?? .photo,
                  url: stored.url,
                  aspectRatio: stored.aspectRatio,
                  videoURL: stored.videoURL)
    }

    @discardableResult
    func post(_ body: String, media: [PostMedia], seedID: UUID?, at location: WriteLocation?) async throws -> Activity {
        let stored = StoredPost(
            id: UUID(), authorID: db.me.id, body: body, seedID: seedID, createdAt: Date(),
            latitude: location?.latitude, longitude: location?.longitude,
            placeIDs: location?.placeIDs ?? [], placeName: location?.placeName,
            media: media.map { StoredMedia(id: $0.id, kind: $0.kind.rawValue,
                                           url: $0.url, aspectRatio: $0.aspectRatio,
                                           videoURL: $0.videoURL) })
        db.posts.insert(stored, at: 0)
        save()
        let seed = seedID.flatMap { id in db.seeds.first { $0.id == id } }
        return activity(id: stored.id, author: db.me, at: stored.createdAt,
                        payload: .text(body: body, media: stored.media.map(Self.media), seed: seed),
                        place: location?.placeName, likes: 0, comments: 0)
    }

    /// Built from the whole world, not from a page of it: a like belongs on
    /// your profile whether or not the thing you liked is still nearby.
    func activity(by userID: UUID, lane: ActivityLane, limit: Int, before: Date?) async throws -> [Activity] {
        let everything = try await activityFeed(scope: .place, place: nil, after: nil, limit: .max).items
        let matched: [Activity]
        switch lane {
        case .posts:
            let merged = wall(of: userID, from: everything)
            // As the server does: the pinned post heads the first page only.
            guard before == nil else {
                matched = merged
                break
            }
            let pinned = merged.first { $0.isPinned && $0.repostedBy == nil }
            return PostTimeline.wallPage(pinned: pinned, merged: merged, limit: limit)
        case .replies:
            // What they said under other people's seeds, each carrying the
            // thing it answers — the mock only records seed comments, so the
            // parent is always a planting here. The server has post comments
            // in the same table and returns both.
            matched = db.comments
                .filter { $0.authorID == userID }
                .sorted { $0.createdAt > $1.createdAt }
                .compactMap { comment in
                    guard let parent = everything.first(where: { $0.id == comment.seedID }) else { return nil }
                    return Activity(
                        id: comment.id,
                        actor: ActivityActor(id: comment.authorID,
                                             displayName: comment.authorDisplayName,
                                             handle: comment.authorHandle,
                                             avatarURL: comment.authorAvatarURL),
                        createdAt: comment.createdAt,
                        payload: .reply(text: comment.text, parent: parent),
                        counts: .init(),
                        placeName: parent.placeName)
                }
        case .reposts:
            // Only your own reposts and likes are recorded here; the personas
            // have no such history, so somebody else's tab is honestly empty
            // rather than quietly showing yours. On the server both are real.
            matched = userID == db.me.id
                ? everything
                    .filter { db.myReposts.contains($0.id) }
                    .sorted { (db.myRepostDates[$0.id] ?? $0.createdAt) > (db.myRepostDates[$1.id] ?? $1.createdAt) }
                : []
        case .likes:
            matched = userID == db.me.id ? everything.filter { db.myLikes.contains($0.id) } : []
        }
        return Array(matched.filter { before == nil || $0.pageDate < before! }.prefix(limit))
    }

    /// Yours *and* what you passed on, which is how a timeline reads
    /// everywhere: a repost is a thing you said, not a private bookmark.
    /// `repostedBy` is what makes the row say so.
    ///
    /// A repost is a second entry rather than a filter over the first, so
    /// reposting your own old post resurfaces it while the original stays at
    /// the date it was written — the whole point of doing it.
    private func wall(of userID: UUID, from everything: [Activity]) -> [Activity] {
        let authored = everything.filter { $0.actor.id == userID }
        var passedOn: [Activity] = []
        if userID == db.me.id, let reposter = allProfiles.first(where: { $0.id == userID }) {
            passedOn = everything.compactMap { activity in
                guard db.myReposts.contains(activity.id) else { return nil }
                var copy = activity
                copy.repostedBy = reposter.actor
                copy.repostedAt = db.myRepostDates[activity.id] ?? activity.createdAt
                return copy
            }
        }
        return (authored + passedOn)
            .sorted { ($0.repostedAt ?? $0.createdAt) > ($1.repostedAt ?? $1.createdAt) }
    }

    /// Keyword search over the same stream the feed reads — post bodies, track
    /// titles, artists and handles. Linear here; a `tsvector` index there.
    func postCount(of userID: UUID) async throws -> Int {
        try await activityFeed(scope: .place, place: nil, after: nil, limit: .max).items
            .filter { $0.actor.id == userID }.count
    }

    func searchActivity(_ query: String, author: UUID?, limit: Int) async throws -> [Activity] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return [] }

        let everything = try await activityFeed(scope: .place, place: nil, after: nil, limit: .max).items
            .filter { author == nil || $0.actor.id == author }
        return Array(everything.filter { activity in
            var haystack = [activity.actor.displayName, activity.actor.handle]
            if case .text(let body, _, _) = activity.payload { haystack.append(body) }
            if let seed = activity.seed {
                haystack += [seed.track.title, seed.track.artistName, seed.track.albumName ?? ""]
            }
            return haystack.contains { $0.lowercased().contains(needle) }
        }.prefix(limit))
    }

    func searchPeople(_ query: String, limit: Int) async throws -> [ActivityActor] {
        guard let term = PeopleSearchQuery.term(query) else { return [] }
        let words = term.split(separator: " ").map(String.init)
        return Array(allProfiles.filter { profile in
            [profile.handle, profile.displayName].contains { field in
                let haystack = field.lowercased()
                return words.allSatisfy(haystack.contains)
            }
        }.prefix(limit).map(\.actor))
    }

    func setReposted(_ reposted: Bool, activityID: UUID) async throws {
        let had = db.myReposts.contains(activityID)
        guard had != reposted else { return }
        if reposted {
            db.myReposts.insert(activityID)
            db.myRepostDates[activityID] = .now
        } else {
            db.myReposts.remove(activityID)
            db.myRepostDates[activityID] = nil
        }
        db.repostCounts[activityID] = max(0, (db.repostCounts[activityID] ?? 0) + (reposted ? 1 : -1))
        save()
    }

    /// Your own written posts only, as RLS allows. What hangs off the post
    /// goes with it, as 002's cascades and 012's trigger do on the server.
    func deletePost(_ activityID: UUID) async throws {
        let mine = db.posts.firstIndex { $0.id == activityID && $0.authorID == db.me.id }
        guard let index = mine else { return }
        db.posts.remove(at: index)
        db.comments.removeAll { $0.seedID == activityID }
        db.myLikes.remove(activityID)
        db.myReposts.remove(activityID)
        db.myRepostDates[activityID] = nil
        db.repostCounts[activityID] = nil
        db.notifications.removeAll { $0.subject.postID == activityID }
        if db.pinnedPosts[db.me.id] == activityID { db.pinnedPosts[db.me.id] = nil }
        save()
    }

    /// Mirrors `set_pinned_post`: one per person, your own posts and
    /// plantings only, refused with the server's words otherwise.
    func setPinnedPost(_ activityID: UUID?) async throws {
        if let activityID {
            let isMine = db.posts.contains { $0.id == activityID && $0.authorID == db.me.id }
                || db.seeds.contains { $0.id == activityID && $0.planterID == db.me.id }
            guard isMine else {
                throw BackendError.constraint(code: "MW007", message: "You can only pin your own posts.")
            }
        }
        db.pinnedPosts[db.me.id] = activityID
        save()
    }

    // MARK: - Profiles

    func currentProfile() async throws -> UserProfile {
        var me = db.me
        me.seedsPlanted = db.seeds.filter { $0.planterID == me.id }.count
        me.seedsCollected = db.myCollections.count
        me.followingCount = db.myFollows.count
        me.followerCount = db.myFollowers.count
        let level = QuestLevels.level(forXP: db.questLedger.xp)
        me.questLevel = level
        me.questBadge = db.questLedger.showBadge ? RankTier.forLevel(level) : nil
        return me
    }

    func profile(_ id: UUID) async throws -> UserProfile {
        if id == db.me.id { return try await currentProfile() }
        guard var profile = allProfiles.first(where: { $0.id == id }) else {
            throw BackendError.notFound
        }
        profile.isFollowedByMe = db.myFollows.contains(id)
        profile.followsYou = db.myFollowers.contains(id)
        profile.seedsPlanted = max(profile.seedsPlanted, db.seeds.filter { $0.planterID == id }.count)
        profile.nameplateID = profile.nameplateID ?? MockFixtures.demoNameplate(for: id)
        // `MEADOW_PLANTER_NAMEPLATE=<id>` dresses every persona in one plate,
        // for Now Playing shots.
        if let plate = ProcessInfo.processInfo.environment["MEADOW_PLANTER_NAMEPLATE"] { profile.nameplateID = plate }
        // Personas never sat through signup, so they have no pinned song.
        // Borrowing the last thing they planted keeps the profile showing what
        // a real account's would, without inventing a track they never chose.
        if profile.favoriteTrack == nil {
            profile.favoriteTrack = db.seeds
                .filter { $0.planterID == id }
                .max { $0.createdAt < $1.createdAt }?.track
        }
        return profile
    }

    // MARK: - Moderation

    func setBlocked(_ blocked: Bool, userID: UUID) async throws {
        if blocked {
            db.myBlocks.insert(userID)
            // Blocking severs the follow in both directions, as the trigger on
            // `user_blocks` does — otherwise unblocking silently restores a
            // relationship the person thought they had ended.
            db.myFollows.remove(userID)
            db.myFollowers.remove(userID)
        } else {
            db.myBlocks.remove(userID)
        }
        save()
    }

    func setMuted(_ muted: Bool, userID: UUID) async throws {
        if muted { db.myMutes.insert(userID) } else { db.myMutes.remove(userID) }
        save()
    }

    func moderationState(for userID: UUID) async throws -> ModerationState {
        ModerationState(isBlocked: db.myBlocks.contains(userID),
                        isMuted: db.myMutes.contains(userID))
    }

    func report(_ subject: ReportSubject, reason: ReportReason, detail: String?) async throws {
        db.myReports.insert(subject.id)
        save()
    }

    func restrictedUsers(muted: Bool) async throws -> [UserProfile] {
        let ids = muted ? db.myMutes : db.myBlocks
        return allProfiles.filter { ids.contains($0.id) }
    }

    /// Mirrors the server's view predicates: blocked and muted people vanish,
    /// and so does anything you reported. Your own rows never do.
    private func isHidden(_ activity: Activity) -> Bool {
        guard activity.actor.id != db.me.id else { return false }
        return db.myBlocks.contains(activity.actor.id)
            || db.myMutes.contains(activity.actor.id)
            || db.myReports.contains(activity.id)
    }

    private func isHidden(_ seed: Seed) -> Bool {
        guard let planterID = seed.planterID else { return db.myReports.contains(seed.id) }
        guard planterID != db.me.id else { return false }
        return db.myBlocks.contains(planterID)
            || db.myMutes.contains(planterID)
            || db.myReports.contains(seed.id)
    }

    func isHandleAvailable(_ handle: String) async throws -> Bool {
        let normalized = handle.lowercased()
        if db.me.handle.lowercased() == normalized { return true }
        return !allProfiles.contains { $0.handle.lowercased() == normalized }
    }

    // MARK: - Meadow+

    /// The demo account is a founding member, as every beta account is on
    /// the server, so the badges, the Founding card and the celebration can
    /// all be walked without a server. Debug's "Simulate free" reads as free.
    func myPlus() async throws -> PlusMembership {
        var plus = db.plus ?? Self.demoFounding(joined: db.me.joinedAt)
        plus.showBadges = db.plusShowBadges
        return plus
    }

    func setShowBadges(_ show: Bool) async throws {
        db.plusShowBadges = show
        db.me.plusBadge = show ? (db.plus ?? Self.demoFounding(joined: db.me.joinedAt)).badge() : nil
        save()
    }

    /// The demo world trusts the transaction it is handed: there is no Apple
    /// signature to check without a server.
    func syncPlusTransaction(jws: String) async throws -> PlusMembership {
        try await myPlus()
    }

    /// The demo world's membership, for tests and previews; nil is Founding.
    func setDemoPlus(_ plus: PlusMembership?) {
        db.plus = plus
        save()
    }

    static func demoFounding(joined: Date) -> PlusMembership {
        PlusMembership(status: .founding, expiresAt: nil, foundingNumber: 142, foundingSince: joined,
                       showBadges: true, inTrial: false, willRenew: false, productID: nil)
    }

    // MARK: - Marker skins

    /// Free skins, plus what was granted, plus what you already wear: the
    /// demo world's answer to 029's migration of today's skins. Quest rewards
    /// are skins you own (030), read from the ledger so older saved ledgers
    /// are backfilled too.
    func ownedMarkerSkins() async throws -> Set<MarkerSkin> {
        let free = MarkerSkinCatalog.bundled.skins.filter { $0.availability == .free }.map(\.id)
        let earned = db.questLedger.skins.compactMap { QuestLevels.skinBySlot[$0.slot] }
        let owned = Set(free).union(db.myMarkerSkins).union(earned).union([db.me.markerSkin])
        // The Meadow+ skins are the membership's, not a grant: owned while a
        // member (Founding or paid), never otherwise.
        let member = (db.plus ?? Self.demoFounding(joined: db.me.joinedAt)).isMember()
        return MarkerSkinCatalog.owned(owned, isMember: member)
    }

    func equipMarkerSkin(_ skin: MarkerSkin, shape: MarkerShape) async throws {
        guard try await ownedMarkerSkins().contains(skin) else {
            throw BackendError.constraint(code: "MWS01", message: "You don't own that marker skin yet.")
        }
        db.me.markerSkin = skin
        db.me.markerShape = shape
        save()
    }

    func ownedNameplates() async throws -> Set<String> {
        let free = NameplateStore.bundled.filter { $0.availability == .free }.map(\.id)
        let earned = db.questLedger.entries.compactMap { NameplateRewards.nameplate(forQuest: $0.questID) }
        let level = NameplateRewards.earned(byLevel: QuestLevels.level(forXP: db.questLedger.xp))
        return Set(free).union(db.myNameplates).union(earned).union(level)
    }

    func equipNameplate(_ nameplateID: String?) async throws {
        if let nameplateID, !(try await ownedNameplates()).contains(nameplateID) {
            throw BackendError.constraint(code: "MWN01", message: "You don't have that nameplate yet.")
        }
        db.me.nameplateID = nameplateID
        save()
    }

    func updateProfile(_ profile: UserProfile) async throws {
        guard profile.id == db.me.id else { return }
        // The song as `PostgRESTBackend` would send it, then the server's guard
        // on it, so a song production would drop or refuse does the same here.
        var profile = profile
        profile.favoriteTrack = ProfilePatch(profile).favoriteTrack
        try Self.guardFavoriteTrack(profile.favoriteTrack)
        // The skin is equipped through `equipMarkerSkin`, never the profile patch.
        profile.markerSkin = db.me.markerSkin
        profile.markerShape = db.me.markerShape
        profile.nameplateID = db.me.nameplateID
        db.me = profile
        save()
    }

    /// The server's favourite-song rule (014's `meadow_guard_urls`, MW006):
    /// links only on Apple's https hosts. A numeric store id is checked too,
    /// because only a catalogue id lets a seed match the song.
    static func guardFavoriteTrack(_ track: MusicTrack?) throws {
        guard let track else { return }
        let links = [track.artworkURL, track.previewURL, track.externalURL].compactMap { $0 }
        guard MusicTrack.isStoreID(track.providerTrackID),
              links.allSatisfy({ MusicTrack.appleMediaURL($0) != nil }) else {
            throw BackendError.constraint(code: "MW006", message: "That song link is not from Apple Music.")
        }
    }

    func follows(_ direction: FollowDirection, userID: UUID, limit: Int, offset: Int) async throws -> [UserProfile] {
        // A little latency so the infinite-scroll spinner is actually visible
        // while developing against the mock.
        try? await Task.sleep(for: .milliseconds(350))

        let pool: [UserProfile]
        if userID == db.me.id {
            // Your own lists are the real ones, not a sample of the directory.
            // Zero has to mean zero: handing back everybody for an empty list
            // is how "0 Followers" opened onto the whole app.
            let ids = direction == .followers ? db.myFollowers : db.myFollows
            pool = allProfiles.filter { ids.contains($0.id) }
        } else {
            // Personas have counts but no stored edges, so their lists are a
            // stable prefix of the directory cut to the size they advertise.
            let owner = try await profile(userID)
            let total = direction == .followers ? owner.followerCount : owner.followingCount
            pool = Array(otherProfiles.filter { $0.id != userID }.prefix(total))
        }

        guard offset < pool.count else { return [] }
        return pool[offset..<min(offset + limit, pool.count)].map(decoratedProfile)
    }

    /// Relationship flags, from the viewer's side.
    private func decoratedProfile(_ profile: UserProfile) -> UserProfile {
        var profile = profile
        profile.isFollowedByMe = db.myFollows.contains(profile.id)
        profile.followsYou = db.myFollowers.contains(profile.id)
        return profile
    }

    func setFollowing(_ following: Bool, userID: UUID) async throws {
        if following { db.myFollows.insert(userID) } else { db.myFollows.remove(userID) }
        if let index = db.profiles.firstIndex(where: { $0.id == userID }) {
            db.profiles[index].followerCount += following ? 1 : -1
        }
        save()
    }

    func recentSeeds(by userID: UUID, limit: Int, before: Date?) async throws -> [Seed] {
        Array(db.seeds
            .filter { $0.planterID == userID && (before == nil || $0.createdAt < before!) }
            .map(card)
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(limit))
    }

    /// Only your own collections exist in the demo world.
    func collectedSeeds(by userID: UUID, limit: Int, before: Date?) async throws -> CollectedSeedsPage {
        guard userID == db.me.id else { return CollectedSeedsPage(seeds: [], next: nil) }
        let all = db.seeds
            .filter { seed in db.myCollections[seed.id].map { before == nil || $0 < before! } ?? false }
            .map(card)
            .sorted { ($0.collectedAt ?? .distantPast) > ($1.collectedAt ?? .distantPast) }
        let page = Array(all.prefix(limit))
        return CollectedSeedsPage(seeds: page, next: page.count == limit ? page.last?.collectedAt : nil)
    }

    // MARK: - Stats

    func activity(days: Int) async throws -> [DailyActivity] {
        let calendar = Calendar.current
        return (0..<days).reversed().map { offset in
            let day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -offset, to: .now)!)
            let planted = db.seeds.filter {
                $0.planterID == db.me.id && calendar.isDate($0.createdAt, inSameDayAs: day)
            }.count
            let collected = db.myCollections.values.filter {
                calendar.isDate($0, inSameDayAs: day)
            }.count
            return DailyActivity(date: day, planted: planted, collected: collected)
        }
    }

    // MARK: - Quests

    /// What the quests count, from the demo world, as 028 counts it.
    private var questActivity: QuestActivity {
        let genres = Dictionary(db.seeds.map { ($0.id, $0.track.genre) }, uniquingKeysWith: { first, _ in first })
        return QuestActivity(
            collected: db.myCollections.map { .init(at: $0.value, genre: genres[$0.key] ?? nil) },
            planted: db.seeds.filter { $0.planterID == db.me.id }.map { .init(at: $0.createdAt, placeIDs: $0.placeIDs) },
            likes: db.likeEvents,
            walkedByDay: db.questLedger.walkedByDay)
    }

    func questBoard() async throws -> QuestBoard {
        QuestBoard(quests: db.questLedger.quests(activity: questActivity), progress: db.questLedger.progress(),
                   grantsRewards: true, syncedAt: .now)
    }

    func claimQuest(_ id: String) async throws -> QuestClaim {
        let claim = try db.questLedger.claim(id, activity: questActivity)
        save()
        return claim
    }

    func recordWalk(meters: Int) async throws {
        let before = db.questLedger.walkedByDay
        db.questLedger.recordWalk(meters: meters)
        // Every sheet open sends the walk; rewriting the whole demo world
        // for an unchanged number cost 100 ms on the main thread.
        if db.questLedger.walkedByDay != before { save() }
    }

    func setQuestBadgeVisible(_ visible: Bool) async throws {
        db.questLedger.showBadge = visible
        save()
    }

    // MARK: - Growth attribution (037)

    /// The demo account's code. Any other well-formed code belongs to the
    /// first other person in the demo world, so the whole flow can be walked.
    static let demoReferralCode = "DEM0C0DE"

    func setSignupSource(_ source: HeardFrom, detail: String?) async throws {
        db.signupSource = source
        save()
    }

    func myReferralCode() async throws -> String { Self.demoReferralCode }

    /// The demo world has no TestFlight to be behind.
    func latestAppVersion() async throws -> String? { nil }

    func redeemReferralCode(_ code: String) async throws -> String? {
        if db.referredBy != nil {
            throw BackendError.constraint(code: "MWG03", message: "You've already used an invite code.")
        }
        guard let code = SignupAttribution.normalizedCode(code) else { return nil }
        if code == Self.demoReferralCode {
            throw BackendError.constraint(code: "MWG02", message: "That's your own invite code.")
        }
        guard let friend = db.profiles.first(where: { $0.id != db.me.id }) else { return nil }
        db.referredBy = friend.id
        save()
        return friend.handle
    }

    // MARK: - Notifications

    func notifications(after cursor: String?, limit: Int) async throws -> NotificationPage {
        let ordered = db.notifications.sorted { $0.lastEventAt > $1.lastEventAt }
        // The cursor is the last row's timestamp. Strictly less-than, so the
        // row the previous page ended on is not handed out twice.
        let start = cursor.flatMap { try? Date($0, strategy: .iso8601) }
        let window = start.map { edge in ordered.filter { $0.lastEventAt < edge } } ?? ordered
        let page = Array(window.prefix(limit))
        return NotificationPage(
            items: page,
            nextCursor: window.count > limit ? page.last?.lastEventAt.formatted(.iso8601) : nil,
            unreadCount: db.notifications.count { !$0.isRead })
    }

    func unreadNotificationCount() async throws -> Int {
        db.notifications.count { !$0.isRead }
    }

    func markNotificationsRead(_ notifications: [MeadowNotification]) async throws {
        let ids = Set(notifications.map(\.id))
        for index in db.notifications.indices where ids.contains(db.notifications[index].id) {
            db.notifications[index].isRead = true
        }
        save()
    }

    func markAllNotificationsRead() async throws {
        for index in db.notifications.indices {
            db.notifications[index].isRead = true
        }
        save()
    }

    /// The demo world has nobody to push from.
    func registerDeviceToken(_ token: String, environment: RemotePush.Environment) async throws {}
    func unregisterDeviceToken(_ token: String) async throws {}

    /// Files one event into the inbox, collapsing it into the row for the same
    /// subject when there is one.
    ///
    /// This is the mock standing in for the server, and it is the only place
    /// the collapse happens. Doing it here rather than in the client is the
    /// whole reason a row can count past a page: the twelfth like finds the
    /// row the first one made, whether or not the app has that page loaded.
    private func record(_ kind: MeadowNotification.Kind,
                        about subject: MeadowNotification.Subject,
                        by actor: ActivityActor? = nil,
                        at date: Date = .now) {
        let id = MeadowNotification(kind: kind, subject: subject, actors: [],
                                    actorCount: 0, lastEventAt: date).id
        if let index = db.notifications.firstIndex(where: { $0.id == id }) {
            db.notifications[index].absorb(actor: actor, at: date)
            // Keep the excerpt and title fresh: a post edited after it was
            // liked should not be quoted in the inbox by its old text.
            db.notifications[index].subject = subject
        } else {
            db.notifications.append(MeadowNotification(
                kind: kind,
                subject: subject,
                actors: actor.map { [$0] } ?? [],
                actorCount: actor == nil ? 0 : 1,
                lastEventAt: date))
        }
        save()
    }

    func activities(ids: [UUID]) async throws -> [Activity] {
        let wanted = Set(ids)
        return try await activityFeed(scope: .place, place: nil, after: nil, limit: .max)
            .items.filter { wanted.contains($0.id) }
    }

    func recentComments(on activityIDs: [UUID], limit: Int) async throws -> [SeedComment] {
        let wanted = Set(activityIDs)
        return Array(db.comments.filter { wanted.contains($0.seedID) }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(limit))
    }

    /// A first inbox for the demo world, covering every shape a row can take:
    /// a written post, a photo with no words, a song shared with no words, a
    /// comment, a follow, and the seed milestones. Without it the inbox is
    /// empty until the community simulator happens to land on your seeds.
    private func seedSampleInbox(places: [Place]) {
        guard db.notifications.isEmpty else { return }
        let people = Array(MockFixtures.personas.prefix(5))
        guard people.count >= 4 else { return }
        let hour: TimeInterval = 3_600

        func myPost(_ body: String, media: [StoredMedia] = [], seedID: UUID? = nil, hoursAgo: Double) -> UUID {
            let id = UUID()
            db.posts.append(StoredPost(
                id: id, authorID: db.me.id, body: body, seedID: seedID,
                createdAt: Date().addingTimeInterval(-hoursAgo * hour),
                likes: 4, comments: 0,
                placeIDs: places.map(\.id), placeName: places.first?.name, media: media))
            return id
        }

        let song = db.seeds.first { $0.planterID != nil && $0.planterID != db.me.id }
        let written = myPost("Found this one under the bridge, worth the detour.", hoursAgo: 30)
        let photo = myPost("", media: [Self.demoMedia(kind: .photo, seed: 3)], hoursAgo: 40)
        let shared = myPost("", seedID: song?.id, hoursAgo: 50)

        let commenter = people[1]
        db.comments.append(SeedComment(
            id: UUID(), seedID: written, authorID: commenter.id,
            authorHandle: commenter.handle, authorDisplayName: commenter.displayName,
            authorAvatarURL: commenter.avatarURL,
            text: "Walked twenty minutes for this and it was worth every step.",
            createdAt: Date().addingTimeInterval(-0.3 * hour)))
        recountComments()

        let ago = { (hours: Double) in Date().addingTimeInterval(-hours * hour) }
        record(.liked, about: .post(id: written, excerpt: ""), by: actor(people[2]), at: ago(2))
        record(.liked, about: .post(id: written, excerpt: ""), by: actor(people[0]), at: ago(0.05))
        record(.commented, about: .post(id: written, excerpt: ""), by: actor(commenter), at: ago(0.3))
        record(.liked, about: .post(id: photo, excerpt: ""), by: actor(people[3]), at: ago(1))
        if song != nil {
            record(.reposted, about: .post(id: shared, excerpt: ""), by: actor(people[0]), at: ago(5))
        }
        record(.followed, about: .you, by: actor(people[2]), at: ago(3))
        if let seed = song {
            let subject = MeadowNotification.Subject.seed(id: seed.id, title: seed.track.title)
            record(.pickedUp, about: subject, by: actor(people[3]), at: ago(8))
            record(.grew(.bloom), about: subject, at: ago(26))
        }
        // Older rows are already read, as they would be by now.
        for index in db.notifications.indices where db.notifications[index].lastEventAt < ago(4) {
            db.notifications[index].isRead = true
        }
    }

    /// A persona as the inbox names them.
    private func actor(_ profile: UserProfile) -> ActivityActor {
        ActivityActor(id: profile.id, displayName: profile.displayName,
                      handle: profile.handle, avatarURL: profile.avatarURL)
    }

    // MARK: - Community simulation

    /// Occasionally another "user" interacts with one of your seeds, so
    /// notifications and pickup milestones can be experienced in mock mode.
    /// Returns a human-readable event when something happened.
    ///
    /// `notifies` is false for a like that did not land on a rung of
    /// `Milestone.thresholds`: the count still moves, but nothing is filed and
    /// nothing should be said, mirroring `meadow_on_activity_reaction` in
    /// `docs/sql/004_milestones.sql`.
    func simulateCommunityActivity() -> (title: String, message: String, seed: Seed, notifies: Bool)? {
        let mySeeds = db.seeds.enumerated().filter { $0.element.planterID == db.me.id && !$0.element.isExpired() }
        guard let (index, _) = mySeeds.randomElement(), Bool.random() else { return nil }

        let persona = MockFixtures.personas.randomElement()!
        if Bool.random() {
            let before = db.seeds[index].growthStage
            db.seeds[index].pickUpCount += 1
            save()
            let seed = decorated(db.seeds[index])
            let subject = MeadowNotification.Subject.seed(id: seed.id, title: seed.track.title)

            record(.pickedUp, about: subject, by: actor(persona))
            // Growth is a milestone nobody performed, so it files with no
            // actor — and only on the crossing, which is the thing that
            // happened. Filing it every pickup after would be a lie told daily.
            if seed.growthStage != before {
                record(.grew(seed.growthStage), about: subject)
            }
            // The mock has no pickup timestamps, so "gaining traction" is a
            // count here where the server will use a rate. The row is the same
            // either way; only what decides to file it differs.
            if seed.pickUpCount == 5 {
                record(.trending, about: subject)
            }

            let milestone = [5, 10, 25, 50].contains(seed.pickUpCount)
                ? ", that's \(seed.pickUpCount) pickups! 🎉" : ""
            return ("Your seed was picked up! 🌱",
                    "\(persona.displayName) picked up “\(seed.track.title)”\(milestone)", seed, true)
        } else {
            db.seeds[index].likeCount += 1
            save()
            let seed = decorated(db.seeds[index])
            // Between milestones the like counts but files nothing, so the
            // collapsed row only resurfaces on a rung, as it does on the server.
            guard let title = Milestone.title(for: .like, count: seed.likeCount) else {
                return ("", "", seed, false)
            }
            record(.liked,
                   about: .seed(id: seed.id, title: seed.track.title),
                   by: actor(persona))
            return (title, "\(persona.displayName) liked “\(seed.track.title)”", seed, true)
        }
    }

    /// Dev tool: wipe everything and start fresh.
    func resetAllData() {
        try? FileManager.default.removeItem(at: fileURL)
        db = Database(
            me: UserProfile(
                id: UUID(),
                handle: "wanderer",
                displayName: "Wanderer",
                bio: "Just planted my first seed 🌱",
                avatarURL: nil,
                markerSkin: .matte,
                joinedAt: .now),
            profiles: MockFixtures.personas,
            seeds: [],
            comments: [])
    }
}

extension MockBackend.StoredPost {
    /// Tolerant decoding, for the reason the database has one: a post already
    /// on disk predates the place columns, and the synthesised initialiser
    /// would throw on them rather than defaulting. In an extension so the
    /// memberwise initialiser survives.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? container.decodeIfPresent(T.self, forKey: key)).flatMap { $0 } ?? fallback
        }
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            authorID: try container.decode(UUID.self, forKey: .authorID),
            body: value(.body, ""),
            seedID: value(.seedID, nil),
            createdAt: value(.createdAt, .now),
            likes: value(.likes, 0),
            comments: value(.comments, 0),
            latitude: value(.latitude, nil),
            longitude: value(.longitude, nil),
            placeIDs: value(.placeIDs, []),
            placeName: value(.placeName, nil),
            media: value(.media, []))
    }
}
#endif
