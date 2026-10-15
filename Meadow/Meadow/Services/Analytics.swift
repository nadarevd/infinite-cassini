import Foundation
import Observation
import os
/// Product analytics: which parts of Meadow people use, and which they ignore.
///
/// ## What this is not
///
/// It is not advertising, not profiling, and not a third-party SDK. Events go
/// to Meadow's own server and nowhere else, which is why the app needs no
/// App Tracking Transparency prompt: nothing here is shared with another
/// company or joined to data from one.
///
/// ## What is deliberately not recorded
///
/// - **No coordinates, ever.** Meadow knows where everybody is standing, which
///   is exactly why that must not reach an analytics row. The server rejects a
///   property whose key looks like a location — see the server's
///   `services/meadow/sql/018_analytics.sql`.
/// - **No free text.** No notes, no search queries, no song titles, no
///   handles. Properties are enum cases, counts and flags. The server caps a
///   string property at 64 characters so a sentence cannot fit.
/// - **No device fingerprint.** The app version and the iOS *major* version
///   only. A full OS build string plus a model narrows a person down faster
///   than most people expect.
///
/// ## Counts that need no events
///
/// How many seeds were planted and collected, by how many people, how often:
/// all of that is already in `seeds` and `collections` because the product
/// needs it, and the owner can count it there. **Do not add an event
/// for something the product tables already record.** An event is for what
/// leaves no trace: a screen opened, a filter used, a flow abandoned.
///
/// ## Delivery
///
/// Events buffer in memory, spill to disk so a force-quit does not lose them,
/// and flush in batches. Analytics must never make the app feel slower or fail
/// a user action, so every failure here is silent and the buffer simply waits.
@MainActor
@Observable
final class Analytics {

    /// Every event the app may send.
    ///
    /// Mirrors the `analytics_event_names` allow-list in the server's `018_analytics.sql`,
    /// which has a foreign key onto it: an event missing from the server's
    /// table is rejected at insert. Adding one means adding it in both places,
    /// on purpose. That friction is the point — it puts the decision "should
    /// the app record this about a person" in a migration where it is visible.
    enum Event: String {
        case appOpened             = "app_opened"
        case sessionStarted        = "session_started"

        case onboardingStarted     = "onboarding_started"
        case onboardingTourDone    = "onboarding_tour_done"
        case onboardingStepShown   = "onboarding_step_shown"
        case onboardingAbandoned   = "onboarding_abandoned"
        case accountCreated        = "account_created"
        // 041: the rest of the funnel, so activation can be measured.
        case onboardingStepDone    = "onboarding_step_completed"
        case onboardingTourStarted = "onboarding_tour_started"
        case appleMusicResult      = "apple_music_result"
        case plantSucceeded        = "plant_succeeded"
        case seedRevealed          = "seed_revealed"
        case seedCollected         = "seed_collected"
        case inviteShared          = "invite_shared"
        case inviteRedeemed        = "invite_redeemed"

        case locationPromptShown   = "location_prompt_shown"
        case locationResult        = "location_result"
        case notificationsResult   = "notifications_result"

        case plantOpened           = "plant_opened"
        case plantAbandoned        = "plant_abandoned"
        case plantBlockedNoDrops   = "plant_blocked_no_drops"
        case collectAttempt        = "collect_attempt"

        case screenViewed          = "screen_viewed"
        case mapLookChanged        = "map_look_changed"
        case genreFilterUsed       = "genre_filter_used"
        case questsOpened          = "quests_opened"
        case statsOpened           = "stats_opened"
        case gardenFilterUsed      = "garden_filter_used"
        case gardenSearchUsed      = "garden_search_used"
        case feedScopeChanged      = "feed_scope_changed"
        case feedRoomWidened       = "feed_room_widened"
        case feedSearchUsed        = "feed_search_used"
        case postComposed          = "post_composed"
        case profileEdited         = "profile_edited"
        case previewPlayed         = "preview_played"
        case externalMusicOpened   = "external_music_opened"

        case moderationAction      = "moderation_action"
    }

    /// A property value. A closed set rather than `Any`, so there is no way to
    /// pass a note or a search query without writing a new case for it.
    enum Value: Equatable {
        case string(String)
        case int(Int)
        case bool(Bool)

        /// Trimmed to what the server accepts. Truncating rather than
        /// rejecting because a dropped event is a silent hole in a chart,
        /// while a clipped enum case is obvious the first time you read it.
        var json: Any {
            switch self {
            case .string(let s): return String(s.prefix(64))
            case .int(let i):    return i
            case .bool(let b):   return b
            }
        }
    }

    struct Record: Codable {
        var sessionID: UUID
        var name: String
        var props: [String: PropValue]
        var appVersion: String
        var osMajor: Int
        var occurredAt: Date
        var userID: UUID?
    }

    /// `Value` is not `Codable` because of the associated types; this is its
    /// on-disk twin. Kept separate so `Value` can stay a nice call-site API.
    enum PropValue: Codable {
        case string(String), int(Int), bool(Bool)

        var json: Any {
            switch self {
            case .string(let s): return s
            case .int(let i):    return i
            case .bool(let b):   return b
            }
        }
    }

    // MARK: - State

    /// Changes on every launch and is stored nowhere else. It exists so
    /// "people who opened quests also opened stats" can be answered without
    /// joining on a person.
    private(set) var sessionID = UUID()

    /// Off switches every send. The buffer is dropped rather than held, so
    /// turning this off does not leave a queue waiting to go out later.
    var isEnabled = true {
        didSet {
            guard isEnabled != oldValue else { return }
            if !isEnabled {
                pending.removeAll()
                try? FileManager.default.removeItem(at: Self.spillURL)
            }
        }
    }

    private var pending: [Record] = []
    private var flushTask: Task<Void, Never>?
    private let sink: any AnalyticsSink

    /// Who the events belong to. Nil before sign-in, which is what makes the
    /// onboarding funnel measurable.
    var userID: UUID?

    /// Batch size and cadence. Small enough that a crash loses little, large
    /// enough that a walk does not become a series of one-row requests.
    private static let batchSize = 20
    private static let flushInterval: Duration = .seconds(30)
    /// A hard ceiling, so an offline week cannot grow the file without limit.
    private static let maxBuffered = 500

    private static let spillURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appending(path: "meadow-analytics.json")
    }()

    init(sink: any AnalyticsSink) {
        self.sink = sink
        pending = Self.readSpill()
    }

    // MARK: - Recording

    /// Record one event. Never throws, never blocks, never shows the user
    /// anything. A analytics failure must not be visible in a product.
    func log(_ event: Event, _ props: [String: Value] = [:]) {
        guard isEnabled else { return }

        var encoded: [String: PropValue] = [:]
        for (key, value) in props.prefix(8) {
            switch value {
            case .string(let s): encoded[key] = .string(String(s.prefix(64)))
            case .int(let i):    encoded[key] = .int(i)
            case .bool(let b):   encoded[key] = .bool(b)
            }
        }

        pending.append(Record(
            sessionID: sessionID,
            name: event.rawValue,
            props: encoded,
            appVersion: Self.appVersion,
            osMajor: Self.osMajor,
            occurredAt: .now,
            userID: userID))

        // Oldest first: recent behaviour is the behaviour worth keeping.
        if pending.count > Self.maxBuffered {
            pending.removeFirst(pending.count - Self.maxBuffered)
        }

        if pending.count >= Self.batchSize {
            Task { await flush() }
        }
    }

    /// Call once per launch and again whenever the app returns from the
    /// background after long enough to count as a new visit.
    func startSession() {
        sessionID = UUID()
        log(.sessionStarted)
    }

    // MARK: - Delivery

    func start() {
        flushTask?.cancel()
        flushTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.flushInterval)
                await self?.flush()
            }
        }
    }

    func stop() {
        flushTask?.cancel()
        flushTask = nil
    }

    /// Send what is buffered. Puts the batch back on failure so an offline
    /// walk is not lost, and writes the spill file either way.
    func flush() async {
        guard isEnabled, !pending.isEmpty else { return }
        let batch = pending
        pending.removeAll()

        do {
            try await sink.send(batch)
            writeSpill()
        } catch AnalyticsError.refused {
            // Dropped, not requeued: a batch the server refuses would sit at
            // the front of the buffer and block every event behind it.
            writeSpill()
        } catch {
            // Back on the front: these happened before anything logged since.
            pending.insert(contentsOf: batch, at: 0)
            if pending.count > Self.maxBuffered {
                pending.removeFirst(pending.count - Self.maxBuffered)
            }
            writeSpill()
        }
    }

    // MARK: - Spill

    /// Written on every flush and read once at launch, so a force-quit or a
    /// crash costs at most the events since the last batch.
    private func writeSpill() {
        guard !pending.isEmpty else {
            try? FileManager.default.removeItem(at: Self.spillURL)
            return
        }
        guard let data = try? JSONEncoder().encode(pending) else { return }
        try? data.write(to: Self.spillURL, options: .atomic)
    }

    private static func readSpill() -> [Record] {
        guard let data = try? Data(contentsOf: spillURL),
              let records = try? JSONDecoder().decode([Record].self, from: data)
        else { return [] }
        return records
    }

    // MARK: - Build identification

    private static let appVersion: String =
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0"

    /// The major version alone. `ProcessInfo`'s full version string plus a
    /// device model is close to a fingerprint, and the question this answers
    /// is only ever "does this break on the old OS".
    private static let osMajor: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
}

// MARK: - Sinks

/// Where events go. A protocol for the same reason `MeadowBackend` is one:
/// the mock world has no server to talk to, and a test should not need one.
protocol AnalyticsSink: Sendable {
    func send(_ records: [Analytics.Record]) async throws
}

/// Drops everything. Used on the mock backend, where there is no server, and
/// in previews.
struct NullAnalyticsSink: AnalyticsSink {
    func send(_ records: [Analytics.Record]) async throws {}
}

/// Logs instead of sending. Debug builds only: it is how you check an event
/// fires without waiting for a round trip or dirtying real data.
///
/// `Logger` rather than `print`, so the events land in the unified log and can
/// be read back from a running device or simulator:
///
///     xcrun simctl spawn booted log stream --predicate 'subsystem == "com.dnadarevic.Meadow"'
///
/// `print` only reaches a debugger console that happens to be attached, which
/// makes it useless the moment the app is running anywhere but Xcode.
struct ConsoleAnalyticsSink: AnalyticsSink {
    private static let log = Logger(subsystem: "com.dnadarevic.Meadow", category: "analytics")

    func send(_ records: [Analytics.Record]) async throws {
        for record in records {
            let props = record.props.map { "\($0.key)=\($0.value.json)" }.sorted().joined(separator: " ")
            // Public: these are event names and enum cases by construction,
            // never anything about a person. See the guards in `Analytics`.
            // `notice`, not `debug`: debug-level messages are memory-only and
            // usually absent from `log show`, which makes them useless for
            // checking an event fired on a device you are not attached to.
            Self.log.notice("\(record.name, privacy: .public)\(props.isEmpty ? "" : " · " + props, privacy: .public)")
        }
    }
}

/// Posts to the `analytics_events` table through PostgREST.
///
/// Insert-only by grant, so a bug here cannot read anybody's events — see the
/// RLS policy in the server's `018_analytics.sql`, which also refuses a
/// `user_id` that is not the caller's own.
struct PostgRESTAnalyticsSink: AnalyticsSink {
    let baseURL: URL
    let token: @Sendable () async -> String?

    func send(_ records: [Analytics.Record]) async throws {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let rows: [[String: Any]] = records.map { record in
            var row: [String: Any] = [
                "session_id":  record.sessionID.uuidString,
                "name":        record.name,
                "props":       record.props.mapValues(\.json),
                "app_version": record.appVersion,
                "os_major":    record.osMajor,
                "occurred_at": formatter.string(from: record.occurredAt),
            ]
            // Always present, null when signed out: PostgREST refuses a bulk
            // insert whose objects have different keys (PGRST102), so leaving
            // it out on some rows rejected every mixed batch.
            row["user_id"] = record.userID?.uuidString ?? NSNull()
            return row
        }

        var request = URLRequest(url: baseURL.appending(path: "analytics_events"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Nothing is read back, and asking for the rows would need a select
        // grant this role deliberately does not have.
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        let token = await token()
        // A row credited to an account but sent without its token is refused
        // as somebody else's, and a refused batch is dropped: wait for a token.
        if token == nil, records.contains(where: { $0.userID != nil }) {
            throw AnalyticsError.rejected("no token yet")
        }
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: rows)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AnalyticsError.rejected("no HTTP response")
        }
        switch http.statusCode {
        case 200..<300:
            return
        case 400..<500:
            // The server read the batch and said no: an id from an account
            // that has since signed out, an event this server does not know,
            // the hourly ceiling. Sending it again gets the same answer.
            throw AnalyticsError.refused(String(data: data, encoding: .utf8) ?? "unknown")
        default:
            throw AnalyticsError.rejected(String(data: data, encoding: .utf8) ?? "unknown")
        }
    }
}

enum AnalyticsError: Error {
    /// Worth retrying: offline, or the server failed.
    case rejected(String)
    /// Never worth retrying: the server refused the batch itself.
    case refused(String)
}
