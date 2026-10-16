import SwiftUI

/// Development switch for onboarding v3 while it is built. Release builds
/// never see v3; Xcode debug builds show it by default so the owner can try
/// it on a phone, and the Settings Developer toggle turns it off.
///
/// Also on with `MEADOW_ONBOARDING=v3` at launch or the `onboarding-v3`
/// autopilot scene.
enum OnboardingV3Flag {
    static let defaultsKey = "meadow.dev.onboardingV3"
    /// The owner is choosing the headline face; both are kept until then.
    static let serifKey = "meadow.dev.onboardingV3Serif"
    /// Set by Settings › Developer › Replay onboarding v3, read once.
    static let replayKey = "meadow.dev.onboardingV3Replay"

    static var isOn: Bool {
        guard FeatureFlags.isDevelopment else { return false }
        #if DEBUG
        if Autopilot.scene == .onboardingV3 { return true }
        #endif
        if ProcessInfo.processInfo.environment["MEADOW_ONBOARDING"] == "v3" { return true }
        #if DEBUG
        // On unless the Developer toggle was turned off.
        return UserDefaults.standard.object(forKey: defaultsKey) as? Bool ?? true
        #else
        return UserDefaults.standard.bool(forKey: defaultsKey)
        #endif
    }

    /// Replays v3 for the signed-in account: nothing is deleted. Only the
    /// onboarding flag is cleared, so the app opens on the flow again; the
    /// account beat then only re-saves the name and handle it already has.
    @MainActor static func replay(_ model: AppModel) {
        UserDefaults.standard.set(true, forKey: defaultsKey)
        UserDefaults.standard.set(true, forKey: replayKey)
        model.settings.hasOnboarded = false
    }

    /// Whether this launch of the flow is a replay; asking clears it.
    static func takeReplay() -> Bool {
        defer { UserDefaults.standard.removeObject(forKey: replayKey) }
        return UserDefaults.standard.bool(forKey: replayKey)
    }

    /// Whether a replay is waiting for the flow, without consuming it.
    static var isReplayPending: Bool { UserDefaults.standard.bool(forKey: replayKey) }

    static func clearReplay() { UserDefaults.standard.removeObject(forKey: replayKey) }

    /// The display face for v3's headlines: New York or SF.
    static func headline(serif: Bool) -> Font {
        serif ? .system(.largeTitle, design: .serif, weight: .regular)
              : .system(.largeTitle, design: .default, weight: .bold)
    }
}
