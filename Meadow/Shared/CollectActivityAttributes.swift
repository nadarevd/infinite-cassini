import ActivityKit
import AppIntents
import Foundation

/// What a running auto-collect session puts on the Lock Screen and in the
/// Dynamic Island.
///
/// Compiled into both the app and the `MeadowLiveActivity` extension, because
/// ActivityKit matches the two sides by this type and nothing else. Kept to
/// plain values on purpose: the extension cannot see `Seed`, the backend or
/// anything else the app knows, and it should not need to.
struct CollectActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Seeds collected since the session started.
        var collectedCount: Int
        /// The most recent seed's song title, nil until the first collect.
        var lastSeedTitle: String?
        /// The artist of that seed, shown under the title where there is room.
        var lastSeedArtist: String?
        /// The latest seeds, oldest first, newest last, at most
        /// `TrailSeed.limit`. Covers are files in the App Group container,
        /// never image data: an activity payload has to stay under 4KB.
        var trail: [TrailSeed] = []
        /// Set on the final update, so the banner left behind reads as a
        /// summary rather than a session still running.
        var endedAt: Date?
        /// Seeds announced by the current pickup alert ("Picked up 3"), 0
        /// outside an alert's window. Several pickups inside the 10 second
        /// alert limit are grouped into the next one.
        var pickedUp: Int = 0

        var isEnded: Bool { endedAt != nil }

        /// The newest seed's cover file, if it has one on disk yet.
        var lastSeedArtwork: String? { trail.last?.artwork }
    }

    /// One seed on the trail along the bottom of the banner.
    struct TrailSeed: Codable, Hashable {
        static let limit = 5

        /// When it was collected, which places it along the session's time.
        var collectedAt: Date
        /// A file name inside `CollectArtwork.directory`. The file may not be
        /// there yet, or ever for a seed with no cover; the banner then draws
        /// a placeholder.
        var artwork: String?
    }

    /// How close to `endsAt` the banner switches to its last-minutes look.
    static let finalMinutes: TimeInterval = 5 * 60

    /// When the session began. With `endsAt`, what the minimal ring measures.
    var startedAt: Date
    /// When it stops on its own. Nil for "until I stop", which has no
    /// countdown to draw and says so instead.
    var endsAt: Date?
}

/// The Stop button inside the Live Activity.
///
/// A `LiveActivityIntent` runs in the app's process rather than the widget's,
/// which is the whole point: stopping has to end the location session and the
/// activity, and only the app holds those. The app installs `handler` at
/// launch; in the extension it stays nil and is never called there.
struct StopCollectingIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop auto-collect"
    static let description = IntentDescription("Ends the running Meadow auto-collect session.")

    /// Set by the app. Nil anywhere else.
    @MainActor static var handler: (() -> Void)?

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        Self.handler?()
        return .result()
    }
}
