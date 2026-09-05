import Foundation

/// The funnel, described as data.
///
/// Six steps, each one idea: credentials, profile, song, catalog, permissions,
/// and the hand-off into the app itself.
///
/// Email and password share a screen because splitting them doubled the taps
/// and broke iOS Password AutoFill, which wants both fields in one form. Name,
/// handle, avatar and banner share one for the same reason in reverse: a banner
/// with an avatar overlapping it is a single profile header, and every app on
/// the phone edits it as one thing. Splitting that across screens would have
/// been the crowded choice, not the merged one.
///
/// Steps are expected to keep changing: the sequence lives in `order`, the
/// copy on the case, so a reshuffle is one array edit and rewording never
/// touches view code.
enum OnboardingStep: String, CaseIterable, Identifiable {
    case account
    case profile
    case song
    case catalog
    case permissions
    case launch

    var id: String { rawValue }

    /// Reorder, delete, or insert here — progress, next and back all follow.
    static let order: [OnboardingStep] = [.account, .profile, .song, .catalog, .permissions, .launch]

    var title: String {
        switch self {
        case .account:     return "Create your account"
        case .profile:     return "Let's get to\nknow you."
        case .song:        return "What's on\nrepeat?"
        case .catalog:     return "Where should\nwe listen?"
        case .permissions: return "A little closer\nto your next favorite."
        case .launch:      return "The world is\nalready playing."
        }
    }

    var subtitle: String? {
        switch self {
        case .account:     return "You'll use this to sign in and to get your garden back."
        case .profile:     return "A name, a handle, and a face to go with them."
        case .song:        return "One song, pinned to your profile. It's the first thing anyone hears about you."
        case .catalog:     return "Where Meadow looks when you search for a song."
        case .permissions: return "Your neighborhood has a soundtrack. Let's find it."
        case .launch:      return "Seeds are planted in every city on the map. Yours starts under your feet."
        }
    }

    /// Every step names its way forward. An unlabelled arrow made the funnel
    /// feel like a form; a verb makes it feel like a decision.
    var continueLabel: String {
        switch self {
        case .account:     return "Create account"
        case .profile:     return "That's me"
        case .song:        return "That's the one"
        case .catalog:     return "Sounds right"
        case .permissions: return "Next"
        case .launch:      return "Start wandering"
        }
    }

    // MARK: - Sequence

    var index: Int { Self.order.firstIndex(of: self) ?? 0 }

    var progress: Double {
        guard !Self.order.isEmpty else { return 0 }
        return Double(index + 1) / Double(Self.order.count)
    }

    var next: OnboardingStep? {
        let position = index + 1
        return position < Self.order.count ? Self.order[position] : nil
    }

    var isFirst: Bool { index == 0 }
}
