#if DEBUG
import Foundation

/// Switches for features that only development builds have.
///
/// One place to see what a development build adds, so nobody has to hunt
/// for them. The whole type is Debug only: TestFlight and App Store builds
/// are Release, and Guideline 2.5.19 does not allow dormant or hidden
/// features in a shipped binary, even unreachable ones. So a call site wraps
/// its use in `#if DEBUG` as well, and the Release build does not contain the
/// code at all. `scripts/audit-release-binary.sh` checks that it stays so.
///
/// Paid-tier gating is a different question and stays in `BetaMode`.
enum FeatureFlags {

    /// Whether this is a development build. Always true where this type
    /// exists; kept so call sites read as a question.
    static let isDevelopment = true

    /// "Simulate a walk" in the Explore map's tools menu, which moves the
    /// location without going outside.
    static let simulateWalk = isDevelopment

    /// The Backend section in Settings with the "Use Meadow server" toggle.
    /// A Release build always talks to the real server.
    static let backendSwitch = isDevelopment

    /// The Developer section in Settings (re-scatter demo seeds and the
    /// other reset tools).
    static let developerTools = isDevelopment
}
#endif
