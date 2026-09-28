import ActivityKit
import CoreLocation
import Foundation
import Observation

/// A timed stretch of auto-collecting, the one time Meadow keeps listening
/// with the app closed.
///
/// Outside a session, location stops when the app leaves the screen. Inside
/// one, `LocationService` holds a background session open, every fix still
/// runs through `AppModel.handleLocationChange`, and a Live Activity shows how
/// many seeds have come in. Persisted, so a relaunch mid-walk picks the same
/// session back up rather than quietly dropping it.
@MainActor
@Observable
final class CollectSession {

    enum Duration: String, Codable, CaseIterable, Identifiable {
        case oneHour, threeHours, untilStopped

        var id: String { rawValue }

        var label: String {
            switch self {
            case .oneHour: "1 hour"
            case .threeHours: "3 hours"
            case .untilStopped: "Until I stop"
            }
        }

        var interval: TimeInterval? {
            switch self {
            case .oneHour: 3600
            case .threeHours: 3 * 3600
            case .untilStopped: nil
            }
        }
    }

    /// Why a session ended, which decides what it says on the way out.
    enum EndReason {
        case stopped, timeUp, stationary, lowPower
    }

    /// The last seed collected, as much of it as the session needs to show.
    struct LastSeed: Codable, Equatable {
        var title: String
        var artist: String
    }

    /// What survives a relaunch.
    private struct Stored: Codable {
        var startedAt: Date
        var endsAt: Date?
        var collectedCount: Int
        var lastSeed: LastSeed?
    }

    private(set) var isRunning = false
    private(set) var startedAt: Date?
    /// Nil while running "until I stop".
    private(set) var endsAt: Date?
    private(set) var collectedCount = 0
    private(set) var lastSeed: LastSeed?

    private let location: LocationService
    private let toasts: ToastCenter
    private var activity: ActivityKit.Activity<CollectActivityAttributes>?
    private var foregroundTimer: Timer?
    private var powerObserver: NSObjectProtocol?

    private static let storageKey = "meadow.collectSession"

    init(location: LocationService, toasts: ToastCenter) {
        self.location = location
        self.toasts = toasts
        location.onBackgroundStall = { [weak self] in self?.end(.stationary) }
        StopCollectingIntent.handler = { [weak self] in self?.end(.stopped) }
        restore()
    }

    // MARK: - Starting and stopping

    /// Starts a session. Asks for "Always" here, at the moment it matters, if
    /// it was not granted during onboarding.
    func start(_ duration: Duration) {
        guard !isRunning else { return }
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            toasts.show("Auto-collect needs Low Power Mode off.", symbol: "battery.25percent")
            return
        }
        if location.authorizationStatus != .authorizedAlways {
            location.requestAlwaysPermission()
        }
        let now = Date.now
        startedAt = now
        endsAt = duration.interval.map { now.addingTimeInterval($0) }
        collectedCount = 0
        lastSeed = nil
        isRunning = true
        persist()
        begin()
        startActivity()
        toasts.show("Auto-collecting \(duration == .untilStopped ? "until you stop" : "for \(duration.label)").",
                    symbol: "leaf.arrow.triangle.circlepath")
    }

    /// Ends the session, whoever asked.
    func end(_ reason: EndReason) {
        guard isRunning else { return }
        isRunning = false
        location.endBackgroundSession()
        foregroundTimer?.invalidate()
        foregroundTimer = nil
        if let powerObserver { NotificationCenter.default.removeObserver(powerObserver) }
        powerObserver = nil
        endActivity()
        UserDefaults.standard.removeObject(forKey: Self.storageKey)

        let seeds = collectedCount == 1 ? "1 seed" : "\(collectedCount) seeds"
        switch reason {
        case .stopped:
            toasts.show("Auto-collect stopped · \(seeds)", symbol: "stop.circle")
        case .lowPower:
            toasts.show("Auto-collect stopped for Low Power Mode · \(seeds)", symbol: "battery.25percent")
            NotificationService.notify(title: "Auto-collect ended · \(seeds)", body: "Low Power Mode turned on.")
        case .timeUp, .stationary:
            // The person may well not be looking, which is what the
            // notification is for; the toast is for when they are.
            toasts.show("Auto-collect ended · \(seeds)", symbol: "leaf.fill")
            NotificationService.notify(
                title: "Auto-collect ended · \(seeds)",
                body: reason == .stationary ? "You stopped moving for a while." : "Your session ran its full time.")
        }
    }

    /// Ends the session if its time is up. Called on every fix and by the
    /// foreground timer, so an expired session never collects one more seed.
    func checkExpiry() {
        guard isRunning, let endsAt, Date.now >= endsAt else { return }
        end(.timeUp)
    }

    /// Counts a collected seed and tells the Live Activity.
    func recordCollect(title: String, artist: String) {
        guard isRunning else { return }
        collectedCount += 1
        lastSeed = LastSeed(title: title, artist: artist)
        persist()
        updateActivity()
    }

    // MARK: - Internals

    /// Everything a running session needs, shared by `start` and `restore`.
    private func begin() {
        location.beginBackgroundSession()
        foregroundTimer?.invalidate()
        foregroundTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkExpiry() }
        }
        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                if ProcessInfo.processInfo.isLowPowerModeEnabled { self?.end(.lowPower) }
            }
        }
    }

    private func persist() {
        guard isRunning, let startedAt else { return }
        let stored = Stored(startedAt: startedAt, endsAt: endsAt,
                            collectedCount: collectedCount, lastSeed: lastSeed)
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    /// Picks a session back up after a relaunch, or ends one that ran out
    /// while the app was gone.
    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            // Nothing to resume, so nothing on the Lock Screen should say
            // otherwise.
            endStrayActivities()
            return
        }
        startedAt = stored.startedAt
        endsAt = stored.endsAt
        collectedCount = stored.collectedCount
        lastSeed = stored.lastSeed
        isRunning = true
        if let endsAt, Date.now >= endsAt {
            end(.timeUp)
            return
        }
        begin()
        activity = ActivityKit.Activity<CollectActivityAttributes>.activities.first
        if activity == nil { startActivity() } else { updateActivity() }
    }

    // MARK: - Live Activity

    private var contentState: CollectActivityAttributes.ContentState {
        .init(collectedCount: collectedCount,
              lastSeedTitle: lastSeed?.title,
              lastSeedArtist: lastSeed?.artist)
    }

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, let startedAt else { return }
        endStrayActivities()
        let attributes = CollectActivityAttributes(startedAt: startedAt, endsAt: endsAt)
        activity = try? ActivityKit.Activity.request(
            attributes: attributes,
            content: .init(state: contentState, staleDate: endsAt))
    }

    private func updateActivity() {
        guard let activity else { return }
        let content = ActivityContent(state: contentState, staleDate: endsAt)
        Task { await activity.update(content) }
    }

    private func endActivity() {
        let content = ActivityContent(state: contentState, staleDate: nil)
        let ending = ActivityKit.Activity<CollectActivityAttributes>.activities
        activity = nil
        Task {
            for activity in ending {
                await activity.end(content, dismissalPolicy: .default)
            }
        }
    }

    /// Left over from a session the app never got to end, a crash or a
    /// force-quit.
    private func endStrayActivities() {
        let stray = ActivityKit.Activity<CollectActivityAttributes>.activities
        guard !stray.isEmpty else { return }
        Task {
            for activity in stray { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
