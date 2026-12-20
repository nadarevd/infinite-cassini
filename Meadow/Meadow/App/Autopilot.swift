#if DEBUG
import Foundation
import CoreLocation

/// Drives the app through one scene on its own, for screen recordings.
///
/// A hand-driven take is never the same twice. This debug driver exercises
/// the actual app's actions and native animations reproducibly. Launching with `MEADOW_AUTOPILOT=<scene>`
/// (via `SIMCTL_CHILD_MEADOW_AUTOPILOT` for `simctl launch`) plays that scene
/// the same way every time. Debug builds only; nothing reads it otherwise.
enum Autopilot {
    enum Scene: String {
        /// `explore`: `MEADOW_GENRE_FILTER=<genre>` turns the genre filter on.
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
        /// Onboarding v3's shell through every beat and camera
        /// (`OnboardingV3Autopilot`), on the demo world.
        case onboardingV3 = "onboarding-v3"
        /// A nearby seed's song "playing" in the Music app, with the seed held
        /// behind the pill, for the Now Playing accessory. `MEADOW_PILL_ARTWORK`
        /// replaces the cover with a URL, for cover checks; `MEADOW_PILL_TITLE`
        /// overrides the title, for truncation checks; `MEADOW_PILL_DETENT`
        /// (`card`, `page`) opens it a second later; `MEADOW_PILL_UNPLANTED`
        /// leaves the seed out, so the pill offers to plant the song;
        /// `MEADOW_PILL_TINT=1` turns the tinted pill on, `=0` off.
        case pill
        /// Every marker skin and state on one page (`MarkerGallery`), for
        /// checks against Figma `Meadow/Markers`. `MEADOW_MARKERS_PAGE`
        /// picks materials, states, taper or motion.
        case markers
        /// Every nameplate, full and compact, animating (`NameplateGallery`).
        /// `MEADOW_NAMEPLATES_COUNT` limits how many, for frame-rate checks.
        case nameplates
        /// Explore with the Quests sheet open on a fixed board, for the
        /// Figma comparison. `MEADOW_QUESTS` picks the frame (`QuestsFrame`).
        case quests
        /// An empty map with the nearest seed ~400 m north-east: the seed
        /// compass and the rustle over its area. `MEADOW_COMPASS=none` has
        /// no seed known (the compass rests, dimmed); `MEADOW_COMPASS_HEADING`
        /// turns the map, for the needle;
        /// `MEADOW_COMPASS_TAP` taps the compass after 4 s.
        case compass
        /// The marker lifecycle beats on the demo map, one after another:
        /// leave, enter wave, expire, your plant, a live plant, collect, a
        /// failed collect, a filter (`LifecycleAutopilot`).
        case lifecycle
        /// The mystery funnel: from 650 m out (rustle only) a walk east into
        /// the demo world, so seeds sprout as mysteries at 500 m and turn
        /// over one by one inside the 50 m ring (`FunnelAutopilot`).
        case funnel
        /// The Meadow+ subscribe moment on its own (`PlusCelebrationView`).
        /// `MEADOW_PLUS_VARIANT` (`member`, `founding`) picks the badge;
        /// `MEADOW_PLUS_AT` freezes it at that many seconds, for frame sheets.
        case plusCelebration = "plus-celebration"
        /// The navigation bar styles: walks the tabs and opens the create
        /// button, then flips the style. `MEADOW_NAVBAR_FLIP=1` only flips,
        /// for a recording over Settings (`MEADOW_SCREEN=settings-bottom`).
        case navbar
    }

    static let plusVariant = ProcessInfo.processInfo.environment["MEADOW_PLUS_VARIANT"]
        .flatMap(PlusCelebration.Variant.init) ?? .member
    static let plusFrozenAt = ProcessInfo.processInfo.environment["MEADOW_PLUS_AT"].flatMap(Double.init)

    /// A demo you, for the celebration's avatar and name row.
    static let plusProfile = UserProfile(id: UUID(), handle: "denis", displayName: "Denis N.",
                                         markerSkin: .metallicGold)

    /// The compass scene's nearest seed, from where you stand.
    static func compassNearest(from here: CLLocationCoordinate2D) -> NearestSeed? {
        guard ProcessInfo.processInfo.environment["MEADOW_COMPASS"] != "none" else { return nil }
        let seed = MockFixtures.offset(here, east: 300, north: 300)
        var nearest = NearestSeed.coarsened(metres: 424, azimuth: CompassPoint.azimuth(from: here, to: seed))
        nearest.area = SeedArea.cell(containing: seed)
        return nearest
    }

    static let compassHeading = ProcessInfo.processInfo.environment["MEADOW_COMPASS_HEADING"].flatMap(Double.init)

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
