import Foundation
import SwiftUI

/// A public Meadow profile — shown on seeds, followable, customizable.
struct UserProfile: Identifiable, Codable, Hashable {
    let id: UUID
    /// Unique, lowercase, no spaces — rendered as @handle.
    var handle: String
    var displayName: String
    var bio: String
    /// Uploaded avatar photo. Falls back to `AvatarPlaceholder` when nil.
    var avatarURL: URL?
    /// Uploaded banner photo. Falls back to a neutral house gradient when nil.
    var bannerURL: URL?
    /// Their own web page, http or https only (`ProfileLinks.website`).
    var website: URL?
    /// A place they chose to name, typed as free text. Never derived from
    /// GPS: where somebody lives is theirs to share or not.
    var location: String?
    /// The song pinned to this profile. Chosen during signup and played when
    /// someone lands on you.
    ///
    /// Client-side for now: the column does not exist in Postgres yet, so a
    /// round trip drops it. Decoding tolerates that — it simply comes back nil.
    var favoriteTrack: MusicTrack?
    var markerSkin: MarkerSkin
    var joinedAt: Date
    var isPremium: Bool = false
    /// One of Meadow's own accounts. Read-only: only the owner sets it, on
    /// the server (scripts/curator.sh), and the app shows the Meadow badge.
    var isCurator: Bool = false
    /// The account that speaks for Meadow itself (023). Read-only like
    /// `isCurator`; set with `curator.sh official grant <email>`.
    var isOfficial: Bool = false
    /// Quest level (028). Public: everyone sees "Level N", never the bar.
    /// Nil from a server without 028, which has no levels to show.
    var questLevel: Int?
    /// The rank badge, nil below level 5 or when its owner hides it.
    var questBadge: RankTier?

    // Social counters.
    var followerCount: Int = 0
    var followingCount: Int = 0
    var seedsPlanted: Int = 0
    var seedsCollected: Int = 0

    // Client-side flags for the current viewer.
    var isFollowedByMe: Bool = false
    /// They follow you. Shown as a pill next to the handle, the way every
    /// social app does, so a follow list says which way the relationship runs.
    var followsYou: Bool = false

    var handleFormatted: String { "@\(handle)" }

    /// Tolerant decoding. Swift's synthesised initialiser throws on a missing
    /// key even when the property has a default, so simply *adding* a field
    /// makes every profile already on disk fail to decode — and a profile
    /// nested inside a saved database takes the whole database down with it.
    /// Every non-identifying key is optional here instead.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? container.decodeIfPresent(T.self, forKey: key)).flatMap { $0 } ?? fallback
        }
        id              = try container.decode(UUID.self, forKey: .id)
        handle          = value(.handle, "")
        displayName     = value(.displayName, "")
        bio             = value(.bio, "")
        avatarURL       = value(.avatarURL, nil)
        bannerURL       = value(.bannerURL, nil)
        website         = value(.website, nil)
        location        = value(.location, nil)
        favoriteTrack   = value(.favoriteTrack, nil)
        markerSkin      = value(.markerSkin, .classic)
        joinedAt        = value(.joinedAt, .now)
        isPremium       = value(.isPremium, false)
        isCurator       = value(.isCurator, false)
        isOfficial      = value(.isOfficial, false)
        questLevel      = value(.questLevel, nil)
        questBadge      = value(.questBadge, nil)
        followerCount   = value(.followerCount, 0)
        followingCount  = value(.followingCount, 0)
        seedsPlanted    = value(.seedsPlanted, 0)
        seedsCollected  = value(.seedsCollected, 0)
        isFollowedByMe  = value(.isFollowedByMe, false)
        followsYou      = value(.followsYou, false)
    }

    init(id: UUID, handle: String, displayName: String, bio: String = "",
         avatarURL: URL? = nil, bannerURL: URL? = nil,
         website: URL? = nil, location: String? = nil, favoriteTrack: MusicTrack? = nil,
         markerSkin: MarkerSkin = .classic, joinedAt: Date = .now, isPremium: Bool = false,
         isCurator: Bool = false, isOfficial: Bool = false,
         followerCount: Int = 0, followingCount: Int = 0,
         seedsPlanted: Int = 0, seedsCollected: Int = 0,
         isFollowedByMe: Bool = false, followsYou: Bool = false) {
        self.id = id
        self.handle = handle
        self.displayName = displayName
        self.bio = bio
        self.avatarURL = avatarURL
        self.bannerURL = bannerURL
        self.website = website
        self.location = location
        self.favoriteTrack = favoriteTrack
        self.markerSkin = markerSkin
        self.joinedAt = joinedAt
        self.isPremium = isPremium
        self.isCurator = isCurator
        self.isOfficial = isOfficial
        self.followerCount = followerCount
        self.followingCount = followingCount
        self.seedsPlanted = seedsPlanted
        self.seedsCollected = seedsCollected
        self.isFollowedByMe = isFollowedByMe
        self.followsYou = followsYou
    }

    /// Avatar fallback now that icon picking is gone — one or two letters from
    /// the display name, the way most social apps do it.
    var initials: String {
        let words = displayName.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

/// Cosmetic ring around your planted seeds on everyone's map.
enum MarkerSkin: String, Codable, CaseIterable, Identifiable {
    case classic, gold, neon, vinyl

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .classic: return "Classic"
        case .gold:    return "Gold"
        case .neon:    return "Neon"
        case .vinyl:   return "Vinyl"
        }
    }

    var requiresPremium: Bool { self != .classic }

    var ringColor: Color {
        switch self {
        case .classic: return .accentColor
        case .gold:    return Color(red: 0.95, green: 0.78, blue: 0.30)
        case .neon:    return Color(red: 0.45, green: 0.95, blue: 0.85)
        case .vinyl:   return Color(red: 0.75, green: 0.55, blue: 0.95)
        }
    }
}
