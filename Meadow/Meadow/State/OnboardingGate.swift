import Foundation

/// Whether a signed-in person sees onboarding or the app. The one rule,
/// used on launch (a restored session) and after every sign-in.
///
/// `hasOnboarded` lives in UserDefaults and belongs to the device, so it is
/// false after a reinstall, a sign-out, or on a second phone, while the
/// account behind the Keychain session is years old. The account decides:
/// one that has been around a while, or has planted or collected anything,
/// is a returning planter and never sees onboarding or the tour again.
enum OnboardingGate {
    enum Decision: Equatable {
        case app
        /// `newAccount`: an account exists but was only just made (Apple), so
        /// the flow carries on with what is still missing.
        case onboarding(newAccount: Bool)
    }

    /// How young an account must be to still owe onboarding.
    static let newAccountWindow: TimeInterval = 10 * 60

    static func decide(isSignedIn: Bool, profile: UserProfile?, hasOnboarded: Bool,
                       replayRequested: Bool = false, now: Date = .now) -> Decision {
        // Settings › Developer › Replay is the only way back in on purpose.
        if replayRequested { return .onboarding(newAccount: false) }
        guard isSignedIn else { return hasOnboarded ? .app : .onboarding(newAccount: false) }
        if hasOnboarded { return .app }
        // Signed in but the profile did not load: never trap an existing
        // account in the funnel over a failed request.
        guard let profile else { return .app }
        return isReturning(profile, now: now) ? .app : .onboarding(newAccount: true)
    }

    static func isReturning(_ profile: UserProfile, now: Date = .now) -> Bool {
        profile.seedsPlanted > 0 || profile.seedsCollected > 0
            || profile.joinedAt <= now.addingTimeInterval(-newAccountWindow)
    }
}
