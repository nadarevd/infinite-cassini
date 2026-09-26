#if DEBUG
import Foundation

/// Drives the app through one scene on its own, for screen recordings.
///
/// The simulator can record the screen but cannot tap it, and a hand-driven
/// take is never the same twice. Launching with `MEADOW_AUTOPILOT=<scene>`
/// (via `SIMCTL_CHILD_MEADOW_AUTOPILOT` for `simctl launch`) plays that scene
/// the same way every time. Debug builds only; nothing reads it otherwise.
enum Autopilot {
    enum Scene: String {
        case explore, seed, plant, garden, feed, profile
    }

    static let scene = ProcessInfo.processInfo.environment["MEADOW_AUTOPILOT"].flatMap(Scene.init)

    /// What the plant scene types into search, one character at a time.
    static let plantQuery = "Golden Hour"
}
#endif
