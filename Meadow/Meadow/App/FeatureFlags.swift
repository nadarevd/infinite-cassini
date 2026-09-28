import Foundation

/// Switches for features that only some builds should have.
///
/// One place to see what a build contains, instead of `#if DEBUG` blocks
/// scattered through the views where nobody can list them. Each flag says
/// which builds it is on in; a call site asks the flag and never checks the
/// build configuration itself.
///
/// "Development" means the Debug configuration: running from Xcode. TestFlight
/// and App Store builds are Release, so a development-only flag is off there
/// and its code is still compiled, so it cannot rot unnoticed.
///
/// Paid-tier gating is a different question and stays in `BetaMode`.
enum FeatureFlags {

    /// Whether this is a development build.
    static let isDevelopment: Bool = {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }()

    /// Development only: "Simulate a walk" in the Explore map's tools menu,
    /// which moves the location without going outside.
    static let simulateWalk = isDevelopment

    /// Development only: the Backend section in Settings with the "Use Meadow
    /// server" toggle. With it off, a build always talks to the real server
    /// and ignores any saved preference, so a shipped build can never end up
    /// on the local demo world.
    static let backendSwitch = isDevelopment

    /// Development only: the Developer section in Settings (re-scatter demo
    /// seeds and the other reset tools).
    static let developerTools = isDevelopment
}
