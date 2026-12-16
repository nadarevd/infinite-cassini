import Foundation
import CoreLocation

/// Everything the app needs from a data source, in one protocol.
/// `MockBackend` implements it fully (local JSON persistence, fixture world);
/// `SupabaseBackend` maps it onto your existing Supabase project via PostgREST.
/// The UI never knows which one it's talking to.
@MainActor
protocol MeadowBackend: AnyObject {
    /// True when nearby seeds come from `nearby_seeds_v3` (036), so seeds out
    /// to `GameRules.discoveryRadius` are drawn as mysteries.
    var mapsMysteries: Bool { get }

    var currentUserID: UUID { get }

    /// Called once at startup (and when a first location fix arrives) so the
    /// backend can prepare — the mock uses it to plant a demo world near you.
    /// `places` is the room chain for that coordinate, so a seeded demo world
    /// lands in the same room the person opening the app is standing in.
    func bootstrap(around coordinate: CLLocationCoordinate2D?, places: [Place]) async

    // Seeds
    /// At most 300 seeds within `radius`, nearest first. A seed you never
    /// revealed comes back with `MusicTrack.withheld` in place of its song;
    /// one within `GameRules.revealRadius` comes back revealed, and the
    /// backend remembers it (`nearby_seeds_v3`, 036). A server without 036
    /// answers from the old `nearby_seeds` (150 m, songs within 80 m).
    func nearbySeeds(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [Seed]
    /// Reveals one seed for good, with its song: the server checks you are
    /// within `GameRules.revealRadius` (MW460) and remembers it (036). Throws
    /// `MeadowBackendError.unsupported` on a server without it.
    func revealSeed(_ id: UUID, at coordinate: CLLocationCoordinate2D) async throws -> Seed
    func gardenSeeds() async throws -> (planted: [Seed], collected: [Seed])
    func plantSeed(track: MusicTrack, message: String?, at location: WriteLocation, lifetime: TimeInterval) async throws -> Seed
    /// Auto-plant's own door (042), so the server counts it apart: free
    /// accounts get 3 a week inside the 10, everybody at most 20 a day.
    func autoPlantSeed(track: MusicTrack, at location: WriteLocation, lifetime: TimeInterval) async throws -> Seed
    /// Undoes your own seed within `GameRules.undoPlantWindow` of planting it,
    /// with its feed row. The server refuses somebody else's or a missing seed
    /// (MW008), a late one (MW009) and one somebody already collected (MW010).
    func unplantSeed(id: UUID) async throws
    /// Picks a seed up. `coordinate` is where the phone is: the server checks
    /// it against `GameRules.collectRadius` itself rather than taking the
    /// client's word for it, which matters once collecting runs in the
    /// background with nobody watching.
    func collect(seedID: UUID, at coordinate: CLLocationCoordinate2D) async throws -> CollectResult
    /// This week's plantings and this account's own limit (021: a curator
    /// can have more than `GameRules.freeWeeklyDropLimit`).
    func plantingAllowance() async throws -> PlantingAllowance
    /// The closest seed you could go and find, coarse on purpose, for the
    /// empty map. Nil when there is none (035: any distance).
    func nearestSeed(to coordinate: CLLocationCoordinate2D) async throws -> NearestSeed?
    /// Every ~150 m area with seeds outside your discovery radius, nearest
    /// first, for the multi-area rustle (`seed_areas`, 034). Throws on a
    /// server without it; the map then rustles the nearest area only.
    func seedAreas(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [SeedArea]
    /// One seed by id. Needed wherever something refers to a seed it does not
    /// carry — a notification row holds an id and a song title, which is
    /// enough to describe the seed and not enough to open it.
    func seed(_ id: UUID) async throws -> Seed

    // Social
    func setLiked(_ liked: Bool, seedID: UUID) async throws

    /// Likes on anything the feed can show. Keyed on the activity, because a
    /// written post has no seed to hang a like on — and a planted seed's
    /// activity id *is* its seed id, so the two never disagree.
    func setLiked(_ liked: Bool, activityID: UUID) async throws
    /// Likes or unlikes one comment under a post (060).
    func setLiked(_ liked: Bool, commentID: UUID) async throws
    /// Reports posts and comments that were shown on screen (061).
    func recordViews(posts: [UUID], comments: [UUID]) async throws
    /// The people who liked or reposted a post, newest first (063). `before`
    /// is the last row's time, for the next page.
    func reactors(of postID: UUID, kind: PostReaction, before: Date?, limit: Int) async throws -> [PostReactor]
    /// Makes a post the caller has just written a quote of another (062).
    func setQuote(postID: UUID, quotedID: UUID) async throws
    /// What each of these posts quotes. A post that quotes nothing is absent.
    func quotes(for postIDs: [UUID]) async throws -> [UUID: QuotedPost]
    /// Views per post; a post never seen is absent (061).
    func viewCounts(posts: [UUID]) async throws -> [UUID: Int]
    func comments(for seedID: UUID) async throws -> [SeedComment]
    /// `replyingTo` names who the comment answers (058); nil is a plain comment.
    func addComment(_ text: String, to seedID: UUID, replyingTo: CommentReply?) async throws -> SeedComment
    /// The conversation under a profile's On repeat song, oldest first. Throws
    /// `MeadowBackendError.unsupported` while the server has no such thread
    /// (024_repeat_song_comments.sql not yet applied), so the player can say so
    /// rather than showing an error.
    func comments(on repeatSong: RepeatSong) async throws -> [SeedComment]
    func addComment(_ text: String, on repeatSong: RepeatSong) async throws -> SeedComment
    func likesGivenThisWeek() async throws -> Int

    // Feed
    /// One page of activity, newest first.
    ///
    /// `after` is an opaque cursor from the previous page — opaque so the
    /// server can change what it encodes (a timestamp now, a rank later)
    /// without the client being rewritten.
    /// `place` is nil for the whole stream — the honest "Everyone" state while
    /// no room has resolved. Filtering is a membership test on the stamped
    /// chain, so scoping to a city costs the same as scoping to a street.
    func activityFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int) async throws -> ActivityPage

    /// The Feed tab's page: `activityFeed` with written posts only (055). No
    /// plantings, collections or quests; a person's seeds live on their
    /// profile. Same cursor. Everything else reads `activityFeed`.
    func postsFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int) async throws -> ActivityPage

    /// Write a post. Media is already stored; `seedID` attaches one of your
    /// own seeds to it.
    @discardableResult
    /// `location` is optional because a post written with no fix still has to
    /// send — it simply belongs to no room until one is known.
    func post(_ body: String, media: [PostMedia], seedID: UUID?, at location: WriteLocation?) async throws -> Activity

    /// One slice of a person's activity, for their profile, newest first.
    /// `before` pages backwards: pass the `ActivityLane.sortDate` of the last
    /// item already shown. Fewer than `limit` back means the end.
    func activity(by userID: UUID, lane: ActivityLane, limit: Int, before: Date?) async throws -> [Activity]

    /// Keyword search across the activity stream — post bodies, tracks, people.
    /// `author` narrows it to one person's own activity, for searching a profile.
    func searchActivity(_ query: String, author: UUID?, limit: Int) async throws -> [Activity]

    /// People whose handle or display name contains the query, ignoring case.
    /// Separate from `searchActivity` because that only reaches people who
    /// have posted: somebody who just joined is otherwise unfindable.
    func searchPeople(_ query: String, limit: Int) async throws -> [ActivityActor]

    /// How many things somebody has put on the feed, for their profile header.
    func postCount(of userID: UUID) async throws -> Int

    func setReposted(_ reposted: Bool, activityID: UUID) async throws

    /// Deletes one of your own posts, with its likes, reposts and replies.
    /// Deleting something already gone is not an error.
    func deletePost(_ activityID: UUID) async throws

    /// Pins one of your own posts to the top of your profile, replacing any
    /// other; nil unpins. The server refuses anything not yours (MW007).
    func setPinnedPost(_ activityID: UUID?) async throws

    // Notifications — things that happened to *you*.
    //
    // Separate from the feed on purpose. The feed is authored by people and
    // read by everyone; an inbox is addressed to one person, collapses many
    // events into one row, and carries a read state nobody else can see.

    /// One page of your inbox, newest activity first.
    ///
    /// Rows are collapsed per subject by whoever produces them — the server in
    /// production, the mock locally — rather than here. Collapsing on the
    /// client would only ever fold the page in hand, so the twelfth like of a
    /// post would open a second row as soon as the first scrolled out.
    func notifications(after cursor: String?, limit: Int) async throws -> NotificationPage

    /// Cheap unread count for the badge, without pulling a page.
    func unreadNotificationCount() async throws -> Int

    /// Marks specific rows read — what opening the inbox does to what it showed.
    ///
    /// Takes the rows rather than their ids: the composite `id` is for
    /// SwiftUI, and a server matching on it would have to parse a string the
    /// client built. Each backend takes the parts it needs.
    func markNotificationsRead(_ notifications: [MeadowNotification]) async throws

    /// The posts (and plantings, whose activity id is the seed id) a page of
    /// notifications refers to, in one request. A notification row carries
    /// only an id and a short title, which names nothing for a photo or a
    /// song; this is what lets every row show *which* post it is about.
    /// Ids that no longer resolve (deleted, blocked) are simply absent.
    func activities(ids: [UUID]) async throws -> [Activity]

    /// The newest comments under these activities, newest first, in one
    /// request, so a "commented on" row can quote what was said.
    func recentComments(on activityIDs: [UUID], limit: Int) async throws -> [SeedComment]

    /// Marks everything read, including rows never scrolled to. The explicit
    /// "clear" gesture, which is not the same as having seen a page.
    func markAllNotificationsRead() async throws

    /// This phone can be pushed to (032). `token` is APNs' token in lowercase
    /// hex; a token another account registered moves to this one.
    func registerDeviceToken(_ token: String, environment: RemotePush.Environment) async throws

    /// Sign-out: this phone stops being pushed to. Leaves anyone else's alone.
    func unregisterDeviceToken(_ token: String) async throws

    // Profiles
    func currentProfile() async throws -> UserProfile
    func profile(_ id: UUID) async throws -> UserProfile
    func updateProfile(_ profile: UserProfile) async throws
    /// The marker skins you own (029's `user_marker_skins`).
    func ownedMarkerSkins() async throws -> Set<MarkerSkin>
    /// Equips a skin you own, in a shape. Refused with MWS01 otherwise (029).
    func equipMarkerSkin(_ skin: MarkerSkin, shape: MarkerShape) async throws
    /// The nameplates you own, free ones included (`my_nameplates()`).
    func ownedNameplates() async throws -> Set<String>
    /// Equips a nameplate you own, or none with nil (`equip_nameplate`).
    /// Refused with MWN01 when not owned or inactive.
    func equipNameplate(_ nameplateID: String?) async throws
    /// Every active nameplate by sort, with its scene when the server has
    /// one this build can draw (`nameplate_catalog()`).
    func nameplateCatalog() async throws -> [NameplateCatalogRow]
    /// Whether a handle is free. Advisory, never a guarantee — somebody can
    /// take it between the check and the write, which is why the write still
    /// has to report a collision in words a person can act on.
    func isHandleAvailable(_ handle: String) async throws -> Bool
    // Meadow+ (`MeadowPlusContract`). Each throws `MeadowBackendError.unsupported`
    // on a server without it, and the app then leans on StoreKit alone.
    /// Your membership, as the server has verified it.
    func myPlus() async throws -> PlusMembership
    func setShowBadges(_ show: Bool) async throws
    /// Hands one verified StoreKit transaction (its JWS) to the server, which
    /// checks Apple's signature itself and answers your membership after it.
    func syncPlusTransaction(jws: String) async throws -> PlusMembership
    func setFollowing(_ following: Bool, userID: UUID) async throws

    // Moderation. App Store Guideline 1.2: an app carrying user content needs
    // a way to filter it, report it, and block the person behind it.
    //
    // Filtering itself is deliberately absent from this protocol — it happens
    // server-side, in the views every read already goes through, because
    // hiding blocked content on the phone leaves it arriving in counts, in
    // search, and in every feature written after somebody forgot to filter.
    func setBlocked(_ blocked: Bool, userID: UUID) async throws
    func setMuted(_ muted: Bool, userID: UUID) async throws
    func moderationState(for userID: UUID) async throws -> ModerationState
    func report(_ subject: ReportSubject, reason: ReportReason, detail: String?) async throws
    /// Everyone the viewer has blocked or muted, for the lists in Settings.
    func restrictedUsers(muted: Bool) async throws -> [UserProfile]
    /// Seeds somebody planted, newest first. `before` pages backwards by
    /// `createdAt`; fewer than `limit` back means the end.
    func recentSeeds(by userID: UUID, limit: Int, before: Date?) async throws -> [Seed]
    /// Seeds somebody collected, newest collection first, each with
    /// `collectedAt` set to when they collected it. `before` pages backwards
    /// by that time. The profile's Seeds tab, now the Feed carries posts only.
    func collectedSeeds(by userID: UUID, limit: Int, before: Date?) async throws -> CollectedSeedsPage
    /// One page of a follow list. Returning fewer than `limit` means the end.
    func follows(_ direction: FollowDirection, userID: UUID, limit: Int, offset: Int) async throws -> [UserProfile]

    // Stats
    func activity(days: Int) async throws -> [DailyActivity]

    // Quests (028)
    /// The board with server-evaluated progress, and your standing. Throws
    /// `MeadowBackendError.unsupported` while the server has no 028, so the
    /// app can fall back to the board it counts itself.
    func questBoard() async throws -> QuestBoard
    /// Claims a finished quest. Safe to repeat: a second claim grants nothing.
    func claimQuest(_ id: String) async throws -> QuestClaim
    /// Today's metres walked, measured on the device. Only ever grows.
    func recordWalk(meters: Int) async throws
    func setQuestBadgeVisible(_ visible: Bool) async throws

    // Growth attribution (037). Each throws `MeadowBackendError.unsupported`
    // on a server without it.
    /// The "How did you hear about Meadow?" answer. Answering again replaces it.
    func setSignupSource(_ source: HeardFrom, detail: String?) async throws
    /// This account's invite code, made on first ask and the same ever after.
    func myReferralCode() async throws -> String
    /// Attributes this account to the code's owner. Returns their handle, or
    /// nil when the code matches nobody. Refuses your own code (MWG02), a
    /// second code (MWG03) and accounts past their first 30 days (MWG04).
    func redeemReferralCode(_ code: String) async throws -> String?

    /// The newest version on TestFlight, as the owner set it (041), or nil
    /// when this server does not say.
    func latestAppVersion() async throws -> String?
}

/// Which side of the follow graph a list is showing.
enum FollowDirection {
    /// People who follow this user.
    case followers
    /// People this user follows.
    case following

    var title: String {
        switch self {
        case .followers: return "Followers"
        case .following: return "Following"
        }
    }
}

/// One bar in the stats chart.
struct DailyActivity: Identifiable, Hashable {
    var date: Date
    var planted: Int
    var collected: Int

    var id: Date { date }
}

enum BackendError: LocalizedError {
    case notFound
    case notConfigured(String)
    case network(String)
    /// A Postgres constraint refused the write. Carries the SQLSTATE code
    /// alongside the message somebody reads, because the two have different
    /// audiences: `23505` is how *code* recognises "already there", and the
    /// message is what a person is shown. Folding the code into the message
    /// meant `collect` could never match on it — the string it was testing for
    /// had already been replaced by the friendly wording.
    case constraint(code: String, message: String)
    /// An account-only request asked for while nobody is signed in. Raised
    /// before the request goes out: sent, it would run as `anon` and come back
    /// "permission denied" (the TestFlight toast of 2026-11-06). Never shown.
    case signedOut

    var errorDescription: String? {
        switch self {
        case .signedOut:                   return "Sign in to see this."
        case .notFound:                    return "That item no longer exists."
        case .notConfigured(let what):     return what
        case .network(let detail):         return detail
        case .constraint(_, let message):  return message
        }
    }
}


/// Something the current backend cannot do yet.
enum MeadowBackendError: LocalizedError {
    case unsupported(String)

    var errorDescription: String? {
        switch self {
        case .unsupported(let detail): return detail
        }
    }
}

extension MeadowBackend {
    func ownedNameplates() async throws -> Set<String> {
        throw MeadowBackendError.unsupported("Nameplates aren't on this server yet.")
    }

    func equipNameplate(_ nameplateID: String?) async throws {
        throw MeadowBackendError.unsupported("Nameplates aren't on this server yet.")
    }

    func nameplateCatalog() async throws -> [NameplateCatalogRow] {
        throw MeadowBackendError.unsupported("Nameplates aren't on this server yet.")
    }

    /// Search across everyone.
    func searchActivity(_ query: String, limit: Int) async throws -> [Activity] {
        try await searchActivity(query, author: nil, limit: limit)
    }
}

extension MeadowBackend {
    var mapsMysteries: Bool { true }
}

extension MeadowBackend {
    /// The demo world counts nothing apart, so an auto-plant is a plant.
    func autoPlantSeed(track: MusicTrack, at location: WriteLocation, lifetime: TimeInterval) async throws -> Seed {
        try await plantSeed(track: track, message: nil, at: location, lifetime: lifetime)
    }
}

extension MeadowBackend {
    func addComment(_ text: String, to seedID: UUID) async throws -> SeedComment {
        try await addComment(text, to: seedID, replyingTo: nil)
    }
}
