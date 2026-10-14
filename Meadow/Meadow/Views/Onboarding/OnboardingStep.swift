import Foundation

/// The funnel, described as data.
///
/// Seven steps, each one idea: credentials, profile, catalog, song, how you
/// heard about Meadow (optional), permissions, and the hand-off into the app
/// itself.
///
/// The catalog is chosen before the song because the song step searches it.
/// The other way round, somebody could pin a song from the preview catalog and
/// then switch to an Apple Music library that does not have it.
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
    case heard
    case permissions
    case launch

    var id: String { rawValue }

    /// Reorder, delete, or insert here — progress, next and back all follow.
    static let order: [OnboardingStep] = [.account, .profile, .catalog, .song, .heard, .permissions, .launch]

    var title: String {
        switch self {
        case .account:     return "Create your account"
        case .profile:     return "Let's get to know you."
        case .song:        return "What's on repeat?"
        case .catalog:     return "Where should we listen?"
        case .heard:       return "How did you hear about Meadow?"
        case .permissions: return "A little closer to your next favorite."
        case .launch:      return "The world is\nalready playing."
        }
    }

    var subtitle: String? {
        switch self {
        case .account:     return "You'll use this to sign in and to get your garden back."
        case .profile:     return nil
        case .song:        return "One song for your profile. It's the first thing anyone hears."
        case .catalog:     return "Meadow searches here when you pick a song."
        case .heard:       return "Optional. It helps us find more people like you."
        case .permissions: return "Location is how Meadow finds seeds near you."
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
        case .catalog:     return "Continue"
        case .heard:       return "Continue"
        case .permissions: return "Continue"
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
