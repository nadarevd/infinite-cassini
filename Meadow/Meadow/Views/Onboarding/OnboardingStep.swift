import Foundation

/// The funnel, described as data.
///
/// Four steps, not six. Email and password were split across two screens,
/// which doubled the taps and — more importantly — broke iOS Password AutoFill
/// and the "save this password" prompt, both of which want the two fields in
/// one form. Name and handle were likewise one question wearing two screens.
///
/// Steps are expected to keep changing: the sequence lives in `order`, the
/// copy on the case, so a reshuffle is one array edit and rewording never
/// touches view code.
enum OnboardingStep: String, CaseIterable, Identifiable {
    case account
    case identity
    case photo
    case permissions

    var id: String { rawValue }

    /// Reorder, delete, or insert here — progress, next and back all follow.
    static let order: [OnboardingStep] = [.account, .identity, .photo, .permissions]

    var title: String {
        switch self {
        case .account:     return "Create your account"
        case .identity:    return "What should we call you?"
        case .photo:       return "Add a profile photo"
        case .permissions: return "One last thing"
        }
    }

    var subtitle: String? {
        switch self {
        case .account:     return "You'll use this to sign in and to get your garden back."
        case .identity:    return "This is the name on every seed you plant."
        case .photo:       return "Optional — your initials work fine."
        case .permissions: return "Meadow is about walking, so it needs two things."
        }
    }

    /// A worded button instead of the arrow, where the action deserves naming.
    var continueLabel: String? {
        switch self {
        case .permissions: return "Start wandering"
        default:           return nil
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
