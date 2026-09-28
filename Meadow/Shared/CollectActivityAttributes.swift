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
    }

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
