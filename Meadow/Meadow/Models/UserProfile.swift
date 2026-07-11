import Foundation
import SwiftUI

/// A public Meadow profile — shown on seeds, followable, customizable.
struct UserProfile: Identifiable, Codable, Hashable {
    let id: UUID
    /// Unique, lowercase, no spaces — rendered as @handle.
    var handle: String
    var displayName: String
    var bio: String
    /// SF Symbol used as the avatar (cosmetic system; remote avatars come later).
    var avatarSymbol: String
    var avatarURL: URL?
    var bannerStyle: BannerStyle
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
}

/// Profile banner cosmetics. Some are earned/purchased (premium) — the
/// storefront itself is stubbed for now.
enum BannerStyle: String, Codable, CaseIterable, Identifiable {
    case meadow, dusk, ocean, sunrise, aurora, vinylNight, goldHour

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .meadow:     return "Meadow"
        case .dusk:       return "Dusk"
        case .ocean:      return "Ocean"
        case .sunrise:    return "Sunrise"
        case .aurora:     return "Aurora"
        case .vinylNight: return "Vinyl Night"
        case .goldHour:   return "Gold Hour"
        }
    }

    var requiresPremium: Bool {
        switch self {
        case .aurora, .vinylNight, .goldHour: return true
        default: return false
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var colors: [Color] {
        switch self {
        case .meadow:     return [Color(red: 0.10, green: 0.35, blue: 0.22), Color(red: 0.26, green: 0.78, blue: 0.48)]
        case .dusk:       return [Color(red: 0.18, green: 0.11, blue: 0.35), Color(red: 0.62, green: 0.31, blue: 0.55)]
        case .ocean:      return [Color(red: 0.04, green: 0.22, blue: 0.42), Color(red: 0.15, green: 0.62, blue: 0.75)]
        case .sunrise:    return [Color(red: 0.85, green: 0.38, blue: 0.25), Color(red: 0.96, green: 0.71, blue: 0.35)]
        case .aurora:     return [Color(red: 0.05, green: 0.28, blue: 0.30), Color(red: 0.35, green: 0.85, blue: 0.70), Color(red: 0.45, green: 0.35, blue: 0.85)]
        case .vinylNight: return [Color(red: 0.08, green: 0.08, blue: 0.10), Color(red: 0.35, green: 0.20, blue: 0.45)]
        case .goldHour:   return [Color(red: 0.55, green: 0.38, blue: 0.05), Color(red: 0.95, green: 0.80, blue: 0.35)]
        }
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
