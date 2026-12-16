import Foundation

/// One thing that happened, by someone, at a time.
///
/// The feed is a stream of *typed events*, not of posts. A post-shaped feed
/// forces every later feature to pretend to be a post — creator events,
/// milestones, shared playlists all end up as a `Post` row with nullable
/// columns bolted on, which is exactly what makes feeds impossible to extend.
///
/// Here, adding a kind of content is a case in `Payload` and a branch in one
/// row view. Nothing else changes: not the store, not the pagination, not the
/// list.
/// The post a quote post carries (062).
enum QuotedPost: Hashable, Sendable {
    case post(Activity)
    /// Deleted, or by someone hidden from the viewer.
    case unavailable
}

struct Activity: Identifiable, Hashable, Sendable {
    let id: UUID
    let actor: ActivityActor
    let createdAt: Date
    var payload: Payload
    var counts: Counts

    /// Set when this appears because somebody passed it on. The item stays the
    /// original — reposting must not copy a post, or edits and counts fork and
    /// the two drift apart forever.
    var repostedBy: ActivityActor?

    /// When it was passed on. This is where the entry belongs in a timeline,
    /// while `createdAt` stays the original's — a repost resurfaces a post, it
    /// does not rewrite the date it was written. That is why the row can read
    /// "You reposted" above a post dated months ago.
    var repostedAt: Date?

    /// Identity *within a list*, which is not identity of the post.
    ///
    /// Reposting your own post is a real thing people do to resurface it, and
    /// it puts the post on your wall twice: once where you wrote it, once where
    /// you passed it on. Both entries carry the same `id` on purpose — they are
    /// the same post, so a like on either has to write the same row — which
    /// means a list keyed on `id` sees a duplicate and stops diffing.
    var timelineID: String {
        guard let reposter = repostedBy else { return id.uuidString }
        return "\(id.uuidString)+\(reposter.id.uuidString)"
    }

    /// The room this belongs to, for the row to name. Deliberately the *name*
    /// and not the coordinate: a feed that prints where a seed is would be a
    /// better map than the map, with no walking involved.
    var placeName: String?

    /// What the viewer has already done to it, held on the item so a tap can be
    /// reflected without refetching the page.
    var isLikedByMe: Bool = false
    var isRepostedByMe: Bool = false

    /// The one post its author pinned to the top of their profile (023).
    /// Carried on every copy so the author's menu can offer Pin or Unpin
    /// wherever they meet the post; only the profile's Posts tab draws it.
    var isPinned: Bool = false

    /// Written on this phone and not yet confirmed by the server: shown at
    /// once so posting feels instant, but nothing can act on it until the
    /// server's row (with its real id) replaces it. See `PostChange`.
    var isPending: Bool = false

    enum Payload: Hashable, Sendable {
        case planted(Seed)
        case collected(Seed)
        case questCompleted(title: String, reward: String)
        /// A written post, optionally carrying media and a seed.
        case text(body: String, media: [PostMedia], seed: Seed?)
        /// Something somebody said under something else.
        ///
        /// Carries the whole parent rather than its id, so the row can show
        /// what was being answered and a tap can open the real thread. A reply
        /// stripped of its parent is a fragment — "lol" on its own tells you
        /// nothing, which is exactly what the Replies lane used to be.
        ///
        /// `indirect` because the parent is an `Activity` and this case lives
        /// inside one.
        indirect case reply(text: String, parent: Activity)
    }

    struct Counts: Hashable, Sendable {
        var likes = 0
        var comments = 0
        var reposts = 0
    }

    /// The seed this activity is about, when it is about one. Lets the row and
    /// the tap target agree without unwrapping the payload twice.
    var seed: Seed? {
        switch payload {
        case .planted(let seed), .collected(let seed): return seed
        case .text(_, _, let seed): return seed
        // The seed being talked about, so the track card under a reply plays
        // the song the conversation is about.
        case .reply(_, let parent): return parent.seed
        case .questCompleted: return nil
        }
    }

    /// Whether this belongs on the Feed tab, which carries written posts only
    /// (055). Plantings, collections and quests live on profiles.
    var isFeedPost: Bool {
        if case .text = payload { return true }
        return false
    }

    /// A reply row shows the comment, not the thing it answers — so opening it
    /// has to push the parent thread instead of itself.
    var openTarget: Activity {
        if case .reply(_, let parent) = payload { return parent }
        return self
    }
}

/// Something attached to a post.
///
/// One type for all three kinds rather than three parallel arrays: a post can
/// mix them, the grid that lays them out does not care which is which, and a
/// fourth kind later is a case rather than a new field on every layer.
struct PostMedia: Identifiable, Hashable, Sendable {
    enum Kind: String, Codable, Hashable, Sendable {
        case photo, video, gif

        /// Shown over the thumbnail. Photos say nothing — they are the default
        /// and a badge on every one of them is just noise.
        var badge: String? {
            switch self {
            case .photo: return nil
            case .video: return "play.fill"
            case .gif:   return "GIF"
            }
        }

        var isBadgeSymbol: Bool { self == .video }
    }

    let id: UUID
    var kind: Kind
    /// The image itself for a photo or GIF; the poster frame for a video.
    var url: URL
    /// Width ÷ height. Stored rather than measured so the row can reserve the
    /// right space before the image arrives — a feed that reflows as pictures
    /// load is the most jarring thing a feed can do.
    var aspectRatio: Double = 1
    /// The playable file, for a video. `url` stays the poster frame so a feed
    /// can draw the row without fetching a megabyte of movie to find out what
    /// the first frame looks like.
    var videoURL: URL?

    init(id: UUID = UUID(), kind: Kind, url: URL, aspectRatio: Double = 1, videoURL: URL? = nil) {
        self.id = id
        self.kind = kind
        self.url = url
        self.aspectRatio = aspectRatio
        self.videoURL = videoURL
    }
}

/// Denormalised author. A feed page must not fan out into a profile fetch per
/// row — that is the classic N+1 that makes a feed feel slow no matter how fast
/// the list is.
struct ActivityActor: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    var displayName: String
    var handle: String
    var avatarURL: URL?
    /// Denormalised like the rest of this type. The paywall sells "the + beside
    /// your name", and a name is read in a feed far more often than on a
    /// profile — so the badge travels with the row rather than needing a
    /// profile fetch to decide whether to draw it.
    var isPremium: Bool = false
    /// Meadow's badges (021, 023), denormalised for the same reason: the feed
    /// draws `Name [badges] @handle` on every row.
    var isCurator: Bool = false
    var isOfficial: Bool = false
    /// The rank badge (028), drawn last in `UserBadges`. Nil below level 5
    /// or when hidden in Settings.
    var badgeTier: RankTier?
    /// The server's `badge_kind`: nil for free accounts and hidden badges.
    var plusBadge: PlusBadgeKind?

    var handleFormatted: String { "@\(handle)" }

    var initials: String {
        let words = displayName.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

extension ActivityActor {
    /// Tolerant decoding. The synthesised initialiser throws on a missing key
    /// even where the property has a default, so anything that ever persists
    /// an actor — a cached notification, say — would fail to decode the day a
    /// field is added. Nothing decodes one from JSON today; this is here so
    /// that staying true is not a requirement.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        displayName = (try? container.decodeIfPresent(String.self, forKey: .displayName)) .flatMap { $0 } ?? "Someone"
        handle = (try? container.decodeIfPresent(String.self, forKey: .handle)) .flatMap { $0 } ?? "someone"
        avatarURL = (try? container.decodeIfPresent(URL.self, forKey: .avatarURL)) .flatMap { $0 }
        isPremium = (try? container.decodeIfPresent(Bool.self, forKey: .isPremium)) .flatMap { $0 } ?? false
        isCurator = (try? container.decodeIfPresent(Bool.self, forKey: .isCurator)) .flatMap { $0 } ?? false
        isOfficial = (try? container.decodeIfPresent(Bool.self, forKey: .isOfficial)) .flatMap { $0 } ?? false
        badgeTier = (try? container.decodeIfPresent(RankTier.self, forKey: .badgeTier)) .flatMap { $0 }
        plusBadge = (try? container.decodeIfPresent(PlusBadgeKind.self, forKey: .plusBadge)) .flatMap { $0 }
    }
}

/// A page of feed, and where to ask for the next one.
///
/// Cursor, never offset. `OFFSET n` makes the database walk and discard n rows,
/// so page 50 costs fifty times page 1, and anything inserted while you read
/// shifts every later page — you see duplicates or miss items. A cursor is a
/// position, so cost is flat and the window is stable under writes.
/// One page of somebody's collected seeds. `next` is the cursor for the page
/// after (the last collection's time), nil at the end. Kept apart from the
/// seeds because a seed the reader may not see is dropped from a page without
/// ending it.
struct CollectedSeedsPage: Sendable {
    var seeds: [Seed]
    var next: Date?
}

struct ActivityPage: Sendable {
    var items: [Activity]
    /// Nil when the end has been reached.
    var nextCursor: String?
}


/// Which slice of the world the feed is showing.
///
/// Meadow's own answer to "For You": `nearby` is the scope no other network
/// can offer, because the content is pinned to places. It is listed second on
/// purpose — following is the honest default until there is enough nearby to
/// fill a screen.
/// The two feeds: people, and a place.
///
/// `place` used to be `nearby`, which described nothing — the scope did no
/// geographic filtering at all and returned the whole stream under a local
/// name. It is now scoped to a named area, and falls back to `Everyone` (still
/// the whole stream, but honestly labelled) until one resolves.
enum FeedScope: String, CaseIterable, Identifiable, Sendable {
    case following
    case place

    var id: String { rawValue }

    /// A place scope is named by the place. The tab only says "Everyone" when
    /// there is genuinely no room to name.
    func title(_ place: Place?) -> String {
        switch self {
        case .following: return "Following"
        case .place:     return place?.name ?? "Everyone"
        }
    }

    func emptyMessage(_ place: Place?) -> String {
        switch self {
        case .following:
            return "Posts from people you follow show up here. Follow someone whose taste you trust, or say something yourself."
        case .place:
            guard let place else { return "No posts yet. Share a find, a photo or a song you can't stop playing, and start the conversation." }
            switch place.level {
            case .neighbourhood, .district:
                return "No posts from \(place.name) yet. Be the first to say something, or widen to a bigger \(place.level.noun)."
            case .city:
                return "No posts from \(place.name) yet. Be the first to say something, or switch to Everyone."
            }
        }
    }
}

extension Notification.Name {
    /// Posted when content a feed would want has appeared — a post written from
    /// the tab bar, or the demo world finishing its first scatter. Whatever feed
    /// is on screen picks it up without the writer knowing that feed exists.
    static let meadowFeedDidChange = Notification.Name("meadow.feedDidChange")

    /// Posted after a like or repost is successfully written, so every other
    /// list showing the same item agrees. See `ActivityReactionChange`.
    static let meadowDidReact = Notification.Name("meadow.didReact")
    /// Posted when a like or repost could not be written and was put back.
    /// The object is the error's message, for a toast.
    static let meadowReactionFailed = Notification.Name("meadow.reactionFailed")
}

/// A reaction that has actually landed on the server.
///
/// The same item is held, by value, in as many lists as happen to be on screen:
/// the feed, four profile lanes, a seed sheet. Without this they each keep
/// whatever they last fetched, which is how a song you just liked could be
/// missing from your own Likes tab until you relaunched.
///
/// Posted only after the write succeeds — an optimistic update that later rolls
/// back must not be broadcast as fact.
struct ActivityReactionChange: Sendable {
    var activityID: UUID
    /// Nil when this reaction did not change.
    var liked: Bool?
    var reposted: Bool?
    /// Whoever applied it already, so it does not apply it twice.
    var source: ObjectIdentifier?

    static let key = "change"

    func post() {
        NotificationCenter.default.post(name: .meadowDidReact, object: nil,
                                        userInfo: [Self.key: self])
    }

    static func from(_ note: Notification) -> ActivityReactionChange? {
        note.userInfo?[key] as? ActivityReactionChange
    }

    /// Folds the change into one item, counts included.
    func apply(to activity: inout Activity) {
        if let liked, liked != activity.isLikedByMe {
            activity.isLikedByMe = liked
            activity.counts.likes = max(0, activity.counts.likes + (liked ? 1 : -1))
        }
        if let reposted, reposted != activity.isRepostedByMe {
            activity.isRepostedByMe = reposted
            activity.counts.reposts = max(0, activity.counts.reposts + (reposted ? 1 : -1))
        }
    }
}


/// Which slice of one person's activity to fetch.
///
/// A profile asks four different questions, and filtering a single page of
/// nearby activity could only ever answer them for whatever happened to be in
/// that page — a like on something across town simply would not appear.
enum ActivityLane: String, CaseIterable, Identifiable, Sendable {
    case posts, replies, reposts, likes

    var id: String { rawValue }

    /// The lanes one person's profile offers.
    ///
    /// Likes are the viewer's own business. What somebody posted or passed on
    /// they chose to publish; a running list of what they merely *liked* is a
    /// more exposing thing than either, and it is read as an endorsement of
    /// every item on it. So it stays on your own profile, where it works as a
    /// way back to things you meant to keep, and appears nowhere else.
    ///
    /// Order is the declaration order regardless, so the tabs do not shuffle
    /// as you move between your profile and somebody else's.
    static func visible(isSelf: Bool) -> [ActivityLane] {
        isSelf ? allCases : allCases.filter { $0 != .likes }
    }
}

extension Activity {
    /// Where this entry sits in a profile lane: when it was reposted, if it
    /// was, otherwise when it was written. It is the order the lanes are
    /// sorted in, so it is also the cursor for the page after.
    var pageDate: Date { repostedAt ?? createdAt }
}
