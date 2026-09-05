import Foundation
import SwiftUI

/// A public Meadow profile — shown on seeds, followable, customizable.
struct UserProfile: Identifiable, Codable, Hashable {
    let id: UUID
    /// Unique, lowercase, no spaces — rendered as @handle.
    var handle: String
    var displayName: String
    var bio: String
    /// Uploaded avatar photo. Falls back to initials when nil.
    var avatarURL: URL?
    /// Uploaded banner photo. Falls back to a neutral house gradient when nil.
    var bannerURL: URL?
    /// The song pinned to this profile. Chosen during signup and played when
    /// someone lands on you.
    ///
    /// Client-side for now: the column does not exist in Postgres yet, so a
    /// round trip drops it. Decoding tolerates that — it simply comes back nil.
    var favoriteTrack: MusicTrack?
    var markerSkin: MarkerSkin
    var joinedAt: Date
    var isPremium: Bool = false

    // Social counters.
    var followerCount: Int = 0
    var followingCount: Int = 0
    var seedsPlanted: Int = 0
    var seedsCollected: Int = 0

    // Client-side flag for the current viewer.
    var isFollowedByMe: Bool = false

    var handleFormatted: String { "@\(handle)" }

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
