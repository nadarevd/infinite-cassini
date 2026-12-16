import Foundation
import CoreLocation

/// A geolocated song dropped by a user. The heart of Meadow.
struct Seed: Identifiable, Codable, Hashable {
    let id: UUID
    /// Nil when the planter deleted their account. A seed someone else had
    /// already collected survives that deletion as an anonymous seed, so the
    /// collector keeps the song; see `DeletedAuthor`.
    var planterID: UUID?
    /// The server's 8-hex-character stand-in for a deleted planter, so two
    /// anonymous seeds from the same gone account still read as one author.
    /// Nil for every normal seed.
    var deletedAuthorTag: String?
    /// The planter's equipped marker skin and shape, resolved by the server at
    /// read time so a skin equipped today applies to seeds planted last week.
    /// Matte whenever the planter does not own what they equipped (029).
    var planterMarkerSkin: MarkerSkin = .matte
    var planterMarkerShape: MarkerShape = .circle
    /// Planted by one of Meadow's own accounts (`profiles.is_curator`, set
    /// only by the owner on the server). The map and player badge these as
    /// Meadow's, so a curated seed never reads as a stranger's.
    var planterIsCurator: Bool = false
    /// The planter is Meadow's official account (023).
    var planterIsOfficial: Bool = false
    var track: MusicTrack
    var message: String?
    var latitude: Double
    var longitude: Double
    var createdAt: Date
    var expiresAt: Date

    // Social counters (server-maintained; mirrored locally in mock mode).
    var pickUpCount: Int = 0
    var likeCount: Int = 0
    var commentCount: Int = 0

    // Client-side flags, filled in by the backend for the current user.
    var isCollectedByMe: Bool = false
    var isLikedByMe: Bool = false
    /// You have stood within `GameRules.revealRadius` of it once, so its song
    /// shows at any distance from now on. The server records it
    /// (`nearby_seeds_v3`'s `is_revealed`); the app also keeps the ids it saw
    /// revealed (`RevealedSeeds`) for a server without 036.
    var isRevealedToMe: Bool = false
    /// Set when this seed appears in the garden's "collected" list.
    var collectedAt: Date?

    /// The named areas this seed sits in, finest first, stamped when planted.
    /// The community feed reads these; the map reads the coordinate. Neither
    /// derives the other at read time.
    var placeIDs: [String] = []
    var placeName: String?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Whether this seed's lifetime has run out at `now`.
    ///
    /// `now` is a parameter rather than a read of `.now` inside the body so the
    /// boundary can actually be exercised by a test. It defaults, so no call
    /// site has to care. This is the *only* spelling of the expiry rule —
    /// `Seed.reach(from:viewer:now:)` calls it rather than repeating `<`.
    func isExpired(at now: Date = .now) -> Bool { expiresAt < now }

    var timeRemaining: TimeInterval { expiresAt.timeIntervalSinceNow }

    /// Seeds visually "grow" with pickups — Pokemon-Go-style evolution.
    var growthStage: GrowthStage {
        switch pickUpCount {
        case ..<3:   return .sprout
        case ..<10:  return .bloom
        default:     return .tree
        }
    }

    enum GrowthStage: String, Codable {
        case sprout, bloom, tree

        var symbolName: String {
            switch self {
            case .sprout: return "leaf.fill"
            case .bloom:  return "camera.macro"
            case .tree:   return "tree.fill"
            }
        }

        var label: String {
            switch self {
            case .sprout: return "Sprout"
            case .bloom:  return "Bloom"
            case .tree:   return "Tree"
            }
        }
    }

    func distance(from coordinate: CLLocationCoordinate2D) -> CLLocationDistance {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
    }
}

/// The stand-in shown where a deleted account's name used to be.
///
/// A plain type so the label rule is testable without a view. A seed is
/// anonymous only when the planter is gone; the tag is optional because an
/// older server sends none, and the label must still read sensibly then.
struct DeletedAuthor: Hashable {
    let tag: String?

    var label: String {
        guard let tag, !tag.isEmpty else { return "deleted-account" }
        return "deleted-account-\(tag)"
    }
}

extension Seed {
    /// Set when the planter's account no longer exists. Views show its label
    /// with a neutral avatar and offer no profile, follow or author actions.
    var deletedAuthor: DeletedAuthor? {
        planterID == nil ? DeletedAuthor(tag: deletedAuthorTag) : nil
    }
}

/// Outcome of a collect attempt.
enum CollectResult: String {
    case collected
    case alreadyCollected
    /// Known position, outside `GameRules.collectRadius`.
    case tooFar
    /// No GPS fix yet — distinct from `tooFar`, which asserts a distance we
    /// do not have. Folding the two together is how the app came to tell
    /// people to walk closer before it knew where they were standing.
    case locationUnknown
    case ownSeed
    case expired
    /// The write was attempted and the backend refused or the network did.
    /// Not a verdict about the seed; the person has already seen a toast.
    case failed
}

/// A comment left on a seed (mini-thread, X-style).
struct SeedComment: Identifiable, Codable, Hashable {
    let id: UUID
    var seedID: UUID
    var authorID: UUID
    var authorHandle: String
    var authorDisplayName: String
    var authorAvatarURL: URL?
    var text: String
    var createdAt: Date
    /// The author's badges, so a reply reads `Name [badges] @handle` like a
    /// post does (023).
    var authorIsCurator: Bool = false
    var authorIsOfficial: Bool = false
    /// Meadow+ and rank, as the server shows them (nil for free authors).
    var authorPlusBadge: PlusBadgeKind?
    var authorBadgeTier: RankTier?
    /// Who this comment answers (058): a comment in the same thread, or the
    /// note, which means the planter. Nil for a plain comment and on servers
    /// before 058.
    var replyToCommentID: UUID?
    var replyToUserID: UUID?
    /// Nil when that person is hidden from the viewer or gone.
    var replyToHandle: String?
    /// Likes on this comment (060). Nil when the server cannot take one yet,
    /// and on a comment still being sent, so no heart is offered.
    var likeCount: Int?
    var isLikedByMe: Bool = false
    /// Times this comment has been shown (061). Nil before the server counts.
    var viewCount: Int?
}

/// What a new comment answers (MEAD-002).
enum CommentReply: Hashable {
    /// The planter's note: the reply goes to the planter.
    case note(planter: UUID)
    case comment(SeedComment)
}

extension SeedComment {
    /// Tolerant decoding, for the reason `Seed`'s has one: the demo world
    /// saves comments to disk, and the badge fields arrived later.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? container.decodeIfPresent(T.self, forKey: key)).flatMap { $0 } ?? fallback
        }
        self.init(id: try container.decode(UUID.self, forKey: .id),
                  seedID: try container.decode(UUID.self, forKey: .seedID),
                  authorID: try container.decode(UUID.self, forKey: .authorID),
                  authorHandle: value(.authorHandle, "someone"),
                  authorDisplayName: value(.authorDisplayName, "Someone"),
                  authorAvatarURL: value(.authorAvatarURL, nil),
                  text: value(.text, ""),
                  createdAt: value(.createdAt, .now),
                  authorIsCurator: value(.authorIsCurator, false),
                  authorIsOfficial: value(.authorIsOfficial, false),
                  authorPlusBadge: value(.authorPlusBadge, nil),
                  authorBadgeTier: value(.authorBadgeTier, nil),
                  replyToCommentID: value(.replyToCommentID, nil),
                  replyToUserID: value(.replyToUserID, nil),
                  replyToHandle: value(.replyToHandle, nil),
                  likeCount: value(.likeCount, nil),
                  isLikedByMe: value(.isLikedByMe, false),
                  viewCount: value(.viewCount, nil))
    }
}

extension Seed {
    /// Tolerant decoding. Swift's synthesised initialiser throws on a missing
    /// key even where a default exists, so adding a field makes every seed
    /// already on disk fail to decode. Declared in an extension on purpose —
    /// an initialiser in the type body would remove the memberwise one.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? container.decodeIfPresent(T.self, forKey: key)).flatMap { $0 } ?? fallback
        }
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            planterID: value(.planterID, nil),
            deletedAuthorTag: value(.deletedAuthorTag, nil),
            planterMarkerSkin: value(.planterMarkerSkin, .matte),
            planterMarkerShape: value(.planterMarkerShape, .circle),
            planterIsCurator: value(.planterIsCurator, false),
            planterIsOfficial: value(.planterIsOfficial, false),
            track: try container.decode(MusicTrack.self, forKey: .track),
            message: value(.message, nil),
            latitude: value(.latitude, 0),
            longitude: value(.longitude, 0),
            createdAt: value(.createdAt, .now),
            expiresAt: value(.expiresAt, .now),
            pickUpCount: value(.pickUpCount, 0),
            likeCount: value(.likeCount, 0),
            commentCount: value(.commentCount, 0),
            isCollectedByMe: value(.isCollectedByMe, false),
            isLikedByMe: value(.isLikedByMe, false),
            isRevealedToMe: value(.isRevealedToMe, false),
            collectedAt: value(.collectedAt, nil),
            placeIDs: value(.placeIDs, []),
            placeName: value(.placeName, nil))
    }
}

/// Discovery + gameplay tuning knobs, in one place.
enum GameRules {
    /// Seeds within this many meters of the user appear on the map as a
    /// mystery marker (Figma `Meadow/Map Engagement` · 07); beyond it only the
    /// rustle says seeds are there. `MysteryFunnel` holds the band edges.
    static let discoveryRadius: CLLocationDistance = 500
    /// Seeds within this many meters can be collected (auto or manual). The
    /// server checks the same number in `collect_seed` (005_seed_distance.sql).
    static let collectRadius: CLLocationDistance = 50
    /// Inside this radius a seed shows its song, and keeps showing it for good.
    /// One ring with collecting (owner, 0.3.0): the blue circle on the map.
    /// Outside it the backend sends no track at all, so there is nothing to
    /// peek at in a network log.
    static let revealRadius: CLLocationDistance = collectRadius
    /// Re-fetch nearby seeds after moving this far from the last fetch. Seeds
    /// crossing the reveal ring are revealed one by one (`reveal_seed`), not
    /// by a refetch.
    static let refetchDistance: CLLocationDistance = 150
    /// Free-tier weekly seed drop allowance. Meadow+ is unlimited. Mirrors
    /// `meadow_weekly_drop_limit()` (021). Only a fallback until the server's
    /// `planting_allowance` answers, since one account can have its own limit.
    static let freeWeeklyDropLimit = 10
    /// Whether the app applies a weekly planting limit at all. Off for now:
    /// everybody plants as much as they like, nothing blocks planting, and the
    /// confirm step says "Unlimited seeds" instead of a counter. Flip to `true`
    /// (and the server switch from 026, `meadow_planting_unlimited()`, to
    /// false) to bring the limit back exactly as it was.
    static let weeklyPlantingLimitEnabled = false
    /// How long after planting a seed can still be undone. Mirrors
    /// `unplant_seed` (027): an undo, not a way to delete seeds.
    static let undoPlantWindow: TimeInterval = 15 * 60
    /// A seed with less than this left wears the Expiring badge on the map.
    static let expiringSoonWindow: TimeInterval = 24 * 3600
    /// Seed lifetime.
    static let freeSeedLifetime: TimeInterval = 5 * 24 * 3600
    static let premiumSeedLifetime: TimeInterval = 30 * 24 * 3600
}
