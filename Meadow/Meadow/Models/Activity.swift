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

    /// What the viewer has already done to it, held on the item so a tap can be
    /// reflected without refetching the page.
    var isLikedByMe: Bool = false
    var isRepostedByMe: Bool = false

    enum Payload: Hashable, Sendable {
        case planted(Seed)
        case collected(Seed)
        case questCompleted(title: String, reward: String)
        /// A written post, optionally carrying media and a seed.
        case text(body: String, media: [PostMedia], seed: Seed?)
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
        case .questCompleted: return nil
        }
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

    init(id: UUID = UUID(), kind: Kind, url: URL, aspectRatio: Double = 1) {
        self.id = id
        self.kind = kind
        self.url = url
        self.aspectRatio = aspectRatio
    }
}

/// Denormalised author. A feed page must not fan out into a profile fetch per
/// row — that is the classic N+1 that makes a feed feel slow no matter how fast
/// the list is.
struct ActivityActor: Identifiable, Hashable, Sendable {
    let id: UUID
    var displayName: String
    var handle: String
    var avatarURL: URL?

    var handleFormatted: String { "@\(handle)" }

    var initials: String {
        let words = displayName.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

/// A page of feed, and where to ask for the next one.
///
/// Cursor, never offset. `OFFSET n` makes the database walk and discard n rows,
/// so page 50 costs fifty times page 1, and anything inserted while you read
/// shifts every later page — you see duplicates or miss items. A cursor is a
/// position, so cost is flat and the window is stable under writes.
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
enum FeedScope: String, CaseIterable, Identifiable, Sendable {
    case following
    case nearby

    var id: String { rawValue }

    var title: String {
        switch self {
        case .following: return "Following"
        case .nearby:    return "Nearby"
        }
    }

    var emptyMessage: String {
        switch self {
        case .following: return "Follow someone whose taste you trust, and what they plant shows up here."
        case .nearby:    return "Nothing planted near you yet. Be the first."
        }
    }
}

extension Notification.Name {
    /// Posted after a new post is written from the tab bar, so whatever feed is
    /// on screen can pick it up without the bar knowing that feed exists.
    static let meadowDidPost = Notification.Name("meadow.didPost")
}


/// Which slice of one person's activity to fetch.
///
/// A profile asks four different questions, and filtering a single page of
/// nearby activity could only ever answer them for whatever happened to be in
/// that page — a like on something across town simply would not appear.
enum ActivityLane: String, CaseIterable, Identifiable, Sendable {
    case posts, replies, reposts, likes

    var id: String { rawValue }
}
