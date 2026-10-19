import ActivityKit
import CoreLocation
import Foundation
import Observation
import OSLog
import UIKit

/// A timed stretch of auto-collecting, the one time Meadow keeps listening
/// with the app closed.
///
/// Outside a session, location stops when the app leaves the screen. Inside
/// one, `LocationService` keeps delivering in the background, every fix still
/// runs through `AppModel.handleLocationChange`, and a Live Activity shows how
/// many seeds have come in. The Live Activity is the only sign it is on (the
/// blue location pill is hidden), so the two always start and end together.
///
/// A session lives exactly as long as the process: background location stops
/// when Meadow is closed, so a relaunch ends what was left rather than
/// resuming it.
@MainActor
@Observable
final class CollectSession {

    /// A session is its Live Activity: with the blue pill hidden, the
    /// activity is the only sign location is in use, so one never exists
    /// without the other.
    var isRunning: Bool { activity != nil }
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

    /// Mirrors the "Auto-collect nearby seeds" setting; turning it off ends
    /// a running session.
    var autoCollectEnabled: Bool {
        didSet { revalidate() }
    }

    private let location: LocationService
    private let toasts: ToastCenter
    private var activity: ActivityKit.Activity<CollectActivityAttributes>?
    private var activityWatch: Task<Void, Never>?
    private var expiryTimer: Timer?
    private var powerObserver: NSObjectProtocol?
    /// A start waiting on the answer to the "Always" prompt, or on iOS's
    /// first authorization report, and when it was asked. "Keep Only While
    /// Using" may report nothing, so an answer that comes much later (from
    /// Settings) starts nothing on its own.
    private var pendingStart: PendingStart?

    init(location: LocationService, toasts: ToastCenter, autoCollectEnabled: Bool) {
        self.location = location
        self.toasts = toasts
        self.autoCollectEnabled = autoCollectEnabled
        location.onAuthorizationChange = { [weak self] status in self?.authorizationChanged(to: status) }
        StopCollectingIntent.handler = { [weak self] in self?.end(.stopped) }
        // Whatever an earlier process left on the Lock Screen is not running.
        endStrayActivities()
        // Written by builds before 0.2.0, which resumed sessions on relaunch.
        UserDefaults.standard.removeObject(forKey: "meadow.collectSession")
    }

    // MARK: - Starting and stopping

    /// Starts a session. Asks for "Always" here, at the moment it matters, if
    /// it was not granted during onboarding, and starts once it is.
    func start(_ duration: Duration) {
        guard !isRunning else { return }
        switch currentBlocker {
        case .autoCollectOff:
            toasts.show("Turn on Auto-collect nearby seeds in Settings first.", symbol: "leaf")
            return
        case .liveActivitiesOff:
            toasts.show("Auto-collect needs Live Activities on for Meadow in Settings.", symbol: "leaf")
            return
        case .lowPower:
            toasts.show("Auto-collect needs Low Power Mode off.", symbol: "battery.25percent")
            return
        case .locationUnknown:
            // Tapped in the instant before iOS reported; decided on the report.
            pendingStart = PendingStart(duration: duration, askedAt: .now, awaitsFirstReport: true)
            return
        case .needsAlways:
            pendingStart = PendingStart(duration: duration, askedAt: .now, awaitsFirstReport: false)
            location.requestAlwaysPermission()
            // iOS shows the upgrade prompt only once, and never when denied,
            // so the toast carries the way out.
            toasts.show("Auto-collect needs location set to Always", symbol: "location",
                        action: .init(title: "Open Settings") {
                            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                            UIApplication.shared.open(url)
                        })
            return
        case nil:
            break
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
        // The activity first: no location work starts without it on screen.
        guard startActivity() else {
            toasts.show("Couldn't start the Live Activity, so auto-collect is off.", symbol: "leaf")
            return
        }
        LocationService.note("CollectSession start duration=\(duration.label)")
        begin()
        toasts.show("Auto-collecting \(duration == .untilStopped ? "until you stop" : "for \(duration.label)")",
                    symbol: "leaf.arrow.triangle.circlepath")
    }

    /// Ends the session, whoever asked.
    func end(_ reason: EndReason) {
        LocationService.note("CollectSession end reason=\(String(describing: reason)) running=\(isRunning)")
        guard isRunning else { return }
        // Cleared before anything else, so nothing below can re-enter.
        activity = nil
        location.endBackgroundSession()
        expiryTimer?.invalidate()
        expiryTimer = nil
        if let powerObserver { NotificationCenter.default.removeObserver(powerObserver) }
        powerObserver = nil
        activityWatch?.cancel()
        activityWatch = nil
        endActivity()

        let seeds = collectedCount == 1 ? "1 seed" : "\(collectedCount) seeds"
        switch reason {
        case .stopped:
            toasts.show("Auto-collect stopped · \(seeds)", symbol: "stop.circle")
        case .lowPower:
            toasts.show("Auto-collect stopped for Low Power Mode · \(seeds)", symbol: "battery.25percent")
            NotificationService.notify(title: "Auto-collect ended · \(seeds)", body: "Low Power Mode turned on.")
        case .lostAlways:
            toasts.show("Auto-collect stopped · location is no longer Always", symbol: "location.slash")
            NotificationService.notify(title: "Auto-collect ended · \(seeds)",
                                       body: "Location access is no longer set to Always.")
        case .timeUp, .stationary:
            // The person may well not be looking, which is what the
            // notification is for; the toast is for when they are.
            toasts.show("Auto-collect ended · \(seeds)", symbol: "leaf.fill")
            NotificationService.notify(
                title: "Auto-collect ended · \(seeds)",
                body: reason == .stationary ? "You stopped moving for a while." : "Your session ran its full time.")
        }
    }

    /// Ends the session if its time is up or the phone has sat still too
    /// long. Called on every fix and by the timer, which keeps firing in the
    /// background because the session keeps the app running.
    func checkExpiry() {
        guard isRunning else { return }
        let stillFor = Date.now.timeIntervalSince(location.stillness.movedAt)
        #if DEBUG
        let simulating = location.isSimulating
        #else
        let simulating = false
        #endif
        if !simulating, stillFor >= Self.stationaryLimit {
            end(.stationary)
            return
        }
        guard let endsAt else { return }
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

    private func begin() {
        location.beginBackgroundSession()
        expiryTimer?.invalidate()
        expiryTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkExpiry() }
        }
        powerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.revalidate() }
        }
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

    /// Requests the activity, which is what makes the session run. False
    /// when iOS refuses it.
    private func startActivity() -> Bool {
        guard let startedAt else { return false }
        endStrayActivities()
        let attributes = CollectActivityAttributes(startedAt: startedAt, endsAt: endsAt)
        // A failure needs no detail: the caller says auto-collect is off.
        activity = try? ActivityKit.Activity.request(
            attributes: attributes,
            content: .init(state: contentState(), staleDate: endsAt))
        guard let activity else { return false }
        // Swiped away, or ended by iOS at its time limit: with the activity
        // gone nothing shows that location is in use, so the session goes too.
        activityWatch = Task { [weak self] in
            for await state in activity.activityStateUpdates where state == .dismissed || state == .ended {
                self?.end(.stopped)
                return
            }
        }
        return true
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

    /// Left over from a session the app never got to end: a crash, a
    /// force-quit, or iOS closing Meadow.
    private func endStrayActivities() {
        let stray = ActivityKit.Activity<CollectActivityAttributes>.activities
        guard !stray.isEmpty else { return }
        Task {
            for activity in stray { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}

// MARK: - Values and rules

/// Kept out of the class body so the session itself reads as its lifecycle.
extension CollectSession {

    enum Duration: String, CaseIterable, Identifiable {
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
        case stopped, timeUp, stationary, lowPower, lostAlways
    }

    /// What keeps a session from running.
    enum Blocker: Equatable {
        case autoCollectOff, liveActivitiesOff, lowPower, locationUnknown, needsAlways

        /// Only real conditions end a running session; the moment before
        /// iOS reports authorization is not one.
        var endsSession: Bool { self != .locationUnknown }

        var endReason: EndReason {
            switch self {
            case .autoCollectOff, .liveActivitiesOff, .locationUnknown: .stopped
            case .lowPower: .lowPower
            case .needsAlways: .lostAlways
            }
        }
    }

    /// The one rule for whether background location and the Live Activity may
    /// run. Checked before a session starts and again whenever an input
    /// changes, so a session never outlives what it needs.
    ///
    /// "Always" is required because it is the only authorization that lets
    /// iOS hide the blue location pill in the background. With "While Using",
    /// seeds are still collected whenever Meadow is open.
    static func blocker(authorization: CLAuthorizationStatus?, isLowPower: Bool,
                        autoCollectEnabled: Bool, activitiesEnabled: Bool) -> Blocker? {
        if !autoCollectEnabled { return .autoCollectOff }
        if !activitiesEnabled { return .liveActivitiesOff }
        if isLowPower { return .lowPower }
        guard let authorization else { return .locationUnknown }
        if authorization != .authorizedAlways { return .needsAlways }
        return nil
    }

    /// How long the phone may sit still before the session ends.
    static let stationaryLimit: TimeInterval = 30 * 60

    /// The last seed collected, as much of it as the session needs to show.
    struct LastSeed: Equatable {
        var title: String
        var artist: String
    }
}

// MARK: - Gate

/// Applying `blocker` to the live inputs, and acting when they change.
extension CollectSession {
    struct PendingStart {
        var duration: Duration
        var askedAt: Date
        var awaitsFirstReport: Bool
    }

    private var currentBlocker: Blocker? {
        Self.blocker(authorization: location.knownAuthorization,
                     isLowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                     autoCollectEnabled: autoCollectEnabled,
                     activitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled)
    }

    /// Ends a running session whose conditions no longer hold.
    private func revalidate() {
        guard isRunning, let blocker = currentBlocker, blocker.endsSession else { return }
        end(blocker.endReason)
    }

    private func authorizationChanged(to status: CLAuthorizationStatus) {
        let pending = pendingStart
        pendingStart = nil
        if let pending, pending.askedAt.timeIntervalSinceNow > -120,
           pending.awaitsFirstReport || status == .authorizedAlways {
            start(pending.duration)
        } else {
            revalidate()
        }
    }
}
