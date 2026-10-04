import SwiftUI
import CoreLocation

/// Design tokens. Liquid Glass handles the navigation layer; these keep the
/// content layer consistent.
enum Theme {
    static let meadowGreen = Color(red: 0.26, green: 0.78, blue: 0.48)
    static let deepGreen = Color(red: 0.10, green: 0.35, blue: 0.22)
    static let artworkFallback = LinearGradient(
        colors: [Color(red: 0.16, green: 0.45, blue: 0.30), Color(red: 0.08, green: 0.22, blue: 0.16)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Shown behind avatars and banners when the user hasn't uploaded a photo.
    static let profilePlaceholder = LinearGradient(
        colors: [Color(red: 0.10, green: 0.35, blue: 0.22), Color(red: 0.26, green: 0.78, blue: 0.48)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Profile banners are a fixed 2:1 so the crop window matches exactly what
    /// the header renders — what you frame is what you get.
    static let bannerAspectRatio: CGFloat = 2
}

extension Int {
    /// "947", "1.2K", "3.4M" — the compact counts X uses on profiles.
    var compactCount: String {
        switch abs(self) {
        case 1_000_000...:
            return String(format: "%.1fM", Double(self) / 1_000_000)
                .replacingOccurrences(of: ".0M", with: "M")
        case 10_000...:
            return "\(self / 1000)K"
        case 1_000...:
            return String(format: "%.1fK", Double(self) / 1000)
                .replacingOccurrences(of: ".0K", with: "K")
        default:
            return "\(self)"
        }
    }
}

extension Date {
    /// "2h ago", "3d ago"
    var relativeShort: String {
        // A post written a moment ago read "in 0 secs": its date is a few
        // milliseconds ahead of the clock the formatter compares against.
        if abs(timeIntervalSinceNow) < 60 { return "just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: .now)
    }

    /// "now", "2m", "15m", "1h", "3d", "2w" — the age beside a comment.
    ///
    /// Narrower than `relativeShort` on purpose: it sits in a trailing column
    /// beside the comment, where "15 min. ago" would take the room the comment
    /// itself needs. No formatter offers this width — the narrowest unit style
    /// still spells out "min" — so it is counted by hand, like `expiryCompact`.
    var ageCompact: String {
        let seconds = max(0, Int(Date.now.timeIntervalSince(self)))
        switch seconds {
        case ..<60:         return "now"
        case ..<3600:       return "\(seconds / 60)m"
        case ..<86_400:     return "\(seconds / 3600)h"
        case ..<604_800:    return "\(seconds / 86_400)d"
        default:            return "\(seconds / 604_800)w"
        }
    }
}

extension TimeInterval {
    /// "5d 3h left", "42m left", "expired"
    /// Just the duration, with no trailing "left".
    ///
    /// For a tile that already carries its own caption: "6d 23h left" sitting
    /// under the word "remaining" says it twice, and is wide enough to wrap and
    /// make that one tile taller than the three beside it.
    var expiryCompact: String {
        guard self > 0 else { return "expired" }
        let hours = Int(self) / 3600
        let days = hours / 24
        if days > 0 { return "\(days)d \(hours % 24)h" }
        if hours > 0 { return "\(hours)h \((Int(self) % 3600) / 60)m" }
        return "\(Int(self) / 60)m"
    }

    var expiryLabel: String {
        guard self > 0 else { return "expired" }
        let hours = Int(self) / 3600
        let days = hours / 24
        if days > 0 { return "\(days)d \(hours % 24)h left" }
        if hours > 0 { return "\(hours)h \((Int(self) % 3600) / 60)m left" }
        return "\(Int(self) / 60)m left"
    }
}

extension CLLocationDistance {
    var walkLabel: String { DistanceText.format(self) }
}

extension CLLocationCoordinate2D: @retroactive Equatable {
    public static func == (lhs: CLLocationCoordinate2D, rhs: CLLocationCoordinate2D) -> Bool {
        lhs.latitude == rhs.latitude && lhs.longitude == rhs.longitude
    }
}
