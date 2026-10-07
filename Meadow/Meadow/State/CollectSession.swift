import ActivityKit
import CoreLocation
import Foundation
import Observation
import UIKit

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
        var trail: [CollectActivityAttributes.TrailSeed]?
    }

    private(set) var isRunning = false
    private(set) var startedAt: Date?
    /// Nil while running "until I stop".
    private(set) var endsAt: Date?
    private(set) var collectedCount = 0
    private(set) var lastSeed: LastSeed?
    /// The latest few seeds as the Live Activity draws them.
    private var trail: [CollectActivityAttributes.TrailSeed] = []
    /// Whether the activity has been redrawn for the last five minutes.
    private var markedFinalMinutes = false
    /// Pickup alerts are limited to one per `alertInterval`; these track the
    /// count the open alert announced and the pickups waiting for the next.
    private var shownPickups = 0
    private var pendingPickups = 0
    private var alertWindowTask: Task<Void, Never>?
    private static let alertInterval: Swift.Duration = .seconds(10)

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
        trail = []
        markedFinalMinutes = false
        resetPickupAlerts()
        CollectArtwork.removeAll()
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
        guard isRunning, let endsAt else { return }
        if Date.now >= endsAt {
            end(.timeUp)
        } else if !markedFinalMinutes, endsAt.timeIntervalSinceNow <= CollectActivityAttributes.finalMinutes {
            // The banner reads the clock only when it is redrawn, so nudge it
            // once as the session enters its last minutes.
            markedFinalMinutes = true
            updateActivity()
        }
    }

    /// Counts a collected seed and tells the Live Activity.
    func recordCollect(seedID: UUID, title: String, artist: String, artworkURL: URL?) {
        guard isRunning else { return }
        collectedCount += 1
        lastSeed = LastSeed(title: title, artist: artist)
        // Named up front; the banner draws a placeholder until the file lands,
        // and the second update below redraws it with the cover. The title
        // never waits on the network.
        trail.append(.init(collectedAt: .now, artwork: CollectArtwork.fileName(for: seedID.uuidString)))
        trail = Array(trail.suffix(CollectActivityAttributes.TrailSeed.limit))
        persist()
        pendingPickups += 1
        announcePickups()
        guard let artworkURL else { return }
        Task {
            let url = ArtworkView.sized(artworkURL, pixels: 192)
            guard let image = await ArtworkStore.shared.image(for: url, maxPixel: 192),
                  CollectArtwork.save(image, id: seedID.uuidString) != nil,
                  isRunning
            else { return }
            updateActivity()
        }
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
                            collectedCount: collectedCount, lastSeed: lastSeed, trail: trail)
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
        trail = stored.trail ?? []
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

    private func contentState(endedAt: Date? = nil) -> CollectActivityAttributes.ContentState {
        .init(collectedCount: collectedCount,
              lastSeedTitle: lastSeed?.title,
              lastSeedArtist: lastSeed?.artist,
              trail: trail,
              endedAt: endedAt,
              pickedUp: endedAt == nil ? shownPickups : 0)
    }

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, let startedAt else { return }
        endStrayActivities()
        let attributes = CollectActivityAttributes(startedAt: startedAt, endsAt: endsAt)
        activity = try? ActivityKit.Activity.request(
            attributes: attributes,
            content: .init(state: contentState(), staleDate: endsAt))
    }

    private func updateActivity(alert: AlertConfiguration? = nil) {
        guard let activity else { return }
        let content = ActivityContent(state: contentState(), staleDate: endsAt)
        Task { await activity.update(content, alertConfiguration: alert) }
    }

    /// Tells the island about pickups, expanding it at most once per
    /// `alertInterval`. A pickup inside the window updates the content
    /// silently and waits; when the window closes, everything that waited is
    /// announced together ("Picked up 3"), which opens a new window.
    private func announcePickups() {
        guard alertWindowTask == nil else {
            updateActivity()
            return
        }
        guard pendingPickups > 0 else { return }
        shownPickups = pendingPickups
        pendingPickups = 0
        let title: LocalizedStringResource = shownPickups == 1 ? "Picked up a seed" : "Picked up \(shownPickups) seeds"
        let body: LocalizedStringResource = "\(lastSeed?.title ?? "") · \(lastSeed?.artist ?? "")"
        updateActivity(alert: AlertConfiguration(title: title, body: body, sound: .default))
        alertWindowTask = Task { [weak self] in
            try? await Task.sleep(for: Self.alertInterval)
            guard let self, !Task.isCancelled, self.isRunning else { return }
            self.alertWindowTask = nil
            self.shownPickups = 0
            if self.pendingPickups > 0 {
                self.announcePickups()
            } else {
                // Drops the "Picked up" label from the expanded view.
                self.updateActivity()
            }
        }
    }

    private func resetPickupAlerts() {
        alertWindowTask?.cancel()
        alertWindowTask = nil
        shownPickups = 0
        pendingPickups = 0
    }

    /// Ends the activity in two steps: an update with an alert, so the island
    /// expands to "Session done" for a moment, then the end itself a few
    /// seconds later, which clears the island and leaves the summary on the
    /// Lock Screen for the system's default time (up to four hours).
    private func endActivity() {
        resetPickupAlerts()
        let content = ActivityContent(state: contentState(endedAt: .now), staleDate: nil)
        let ending = ActivityKit.Activity<CollectActivityAttributes>.activities
        activity = nil
        guard !ending.isEmpty else { return }
        let seeds = collectedCount == 1 ? "1 seed" : "\(collectedCount) seeds"
        let alert = AlertConfiguration(
            title: "Auto-collect done",
            body: collectedCount == 0 ? "No seeds this time" : "\(seeds) collected",
            sound: .default)
        // A manual Stop can leave the app in the background with nothing
        // else keeping it awake, so hold on long enough to finish both steps.
        let background = UIApplication.shared.beginBackgroundTask(withName: "End auto-collect activity")
        Task {
            for activity in ending {
                await activity.update(content, alertConfiguration: alert)
            }
            try? await Task.sleep(for: .seconds(4))
            for activity in ending {
                await activity.end(content, dismissalPolicy: .default)
            }
            UIApplication.shared.endBackgroundTask(background)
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
