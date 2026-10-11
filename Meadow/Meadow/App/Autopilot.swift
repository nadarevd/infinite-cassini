#if DEBUG
import Foundation

/// Drives the app through one scene on its own, for screen recordings.
///
/// A hand-driven take is never the same twice. This debug driver exercises
/// the actual app's actions and native animations reproducibly. Launching with `MEADOW_AUTOPILOT=<scene>`
/// (via `SIMCTL_CHILD_MEADOW_AUTOPILOT` for `simctl launch`) plays that scene
/// the same way every time. Debug builds only; nothing reads it otherwise.
enum Autopilot {
    enum Scene: String {
        case explore, seed, expanded, plant, garden, feed, profile, reel
        /// Opens the song search and leaves it alone, for hand testing and
        /// screenshots of the sheet itself. Skips the weekly allowance check.
        case search
        /// Opens your profile with Edit Profile on top, for screenshots of
        /// the sheet.
        case editProfile
        /// Starts a one-hour auto-collect session on the simulated walk, for
        /// the Live Activity.
        case collect
        /// Opens the Explore map's activity sheet (the latest five).
        case inbox
        /// Opens the Feed's full Activity sheet.
        case activity
        /// Starts first-run onboarding on the demo world, whatever the saved
        /// settings say, so the whole funnel, account creation included, can
        /// be walked without creating an account on the real server.
        case onboarding
        /// A nearby seed's song "playing" in the Music app, with the seed held
        /// behind the pill, for the Now Playing accessory. `MEADOW_PILL_ARTWORK`
        /// replaces the cover with a URL, for cover checks; `MEADOW_PILL_TITLE`
        /// overrides the title, for truncation checks; `MEADOW_PILL_DETENT`
        /// (`card`, `page`) opens it a second later; `MEADOW_PILL_UNPLANTED`
        /// leaves the seed out, so the pill offers to plant the song.
        case pill
        /// Every marker skin and state on one page (`MarkerGallery`), for
        /// checks against Figma `Meadow/Markers`. `MEADOW_MARKERS_PAGE`
        /// picks materials, states, taper or motion.
        case markers
        /// Explore with the Quests sheet open on a fixed board, for the
        /// Figma comparison. `MEADOW_QUESTS` picks the frame (`QuestsFrame`).
        case quests
    }

    /// Which Figma frame the quests scene reproduces.
    enum QuestsFrame: String {
        case filled, scrolled, newcomer, done, offline, levelUp, tierUp, explore, profile

        /// Explore and Profile frames show the entry points, not the sheet.
        var opensSheet: Bool { self != .explore && self != .profile }
    }

    static let questsFrame: QuestsFrame? = scene == .quests || scene == .profile
        ? ProcessInfo.processInfo.environment["MEADOW_QUESTS"].flatMap(QuestsFrame.init) ?? (scene == .quests ? .filled : nil)
        : nil

    static let scene = ProcessInfo.processInfo.environment["MEADOW_AUTOPILOT"].flatMap(Scene.init)

    /// What the plant scene types into search, one character at a time.
    static let plantQuery = scene == .reel ? "Levitating Dua Lipa" : "Sunflower Post Malone"

    @MainActor static var didPlant = false
    static let orbit = Notification.Name("meadow.trailer.orbit")

    /// Timing markers let the compositor cut the recorded actions, not guessed delays.
    static func mark(_ name: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("trailer-events.jsonl")
        let line = "{\"event\":\"\(name)\",\"uptime\":\(ProcessInfo.processInfo.systemUptime)}\n"
        guard let data = line.data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else { try? data.write(to: url) }
    }
}
#endif
