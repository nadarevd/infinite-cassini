import SwiftUI

/// Development switch for onboarding v3 while it is built. The existing
/// onboarding stays the default; release builds never see v3.
///
/// On with `MEADOW_ONBOARDING=v3` at launch, the `onboarding-v3` autopilot
/// scene, or the Settings Developer toggle (read when onboarding next shows).
enum OnboardingV3Flag {
    static let defaultsKey = "meadow.dev.onboardingV3"
    /// The owner is choosing the headline face; both are kept until then.
    static let serifKey = "meadow.dev.onboardingV3Serif"

    static var isOn: Bool {
        guard FeatureFlags.isDevelopment else { return false }
        #if DEBUG
        if Autopilot.scene == .onboardingV3 { return true }
        #endif
        return ProcessInfo.processInfo.environment["MEADOW_ONBOARDING"] == "v3"
            || UserDefaults.standard.bool(forKey: defaultsKey)
    }

    /// The display face for v3's headlines: New York or SF.
    static func headline(serif: Bool) -> Font {
        serif ? .system(.largeTitle, design: .serif, weight: .regular)
              : .system(.largeTitle, design: .default, weight: .bold)
    }
}
