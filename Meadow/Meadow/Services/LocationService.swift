import Foundation
import CoreLocation
import Observation

/// Single source of truth for "where is the player right now".
/// Wraps CoreLocation, tracks a session odometer for quests/stats, and offers
/// a dev walk simulator (the sound-seed "flask button", reborn) so the whole
/// discovery loop can be tested from a couch.
@MainActor
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {

    private let manager = CLLocationManager()

    /// Real GPS fix (nil until the first update).
    private(set) var gpsCoordinate: CLLocationCoordinate2D?
    private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined

    /// Meters walked while the app is open (persists across launches).
    private(set) var odometerMeters: Double
    private var lastOdometerLocation: CLLocation?
    /// Where distance goes for charting. Set by AppModel at startup.
    weak var distanceLog: DistanceLog?

    // Simulation
    private(set) var isSimulating = false
    private var simulatedCoordinate: CLLocationCoordinate2D?
    private var simulationTarget: CLLocationCoordinate2D?
    private var simulationTimer: Timer?

    /// What the rest of the app should treat as the user's position.
    var currentCoordinate: CLLocationCoordinate2D? {
        isSimulating ? simulatedCoordinate : gpsCoordinate
    }

    /// How far off the last real fix may be, in metres (negative: invalid).
    private(set) var gpsAccuracy: CLLocationAccuracy = -1

    /// The worst fix that may plant or collect. The collect radius is tens of
    /// metres, so a fix that could be off by more decides nothing.
    static let actionableAccuracy: CLLocationAccuracy = 50

    /// False when Precise Location is off for Meadow. Then every fix is
    /// kilometres wide, and planting or collecting from it would put a seed
    /// in the wrong neighbourhood or hand one over that nobody walked to.
    var isPrecise: Bool { manager.accuracyAuthorization == .fullAccuracy }

    /// `currentCoordinate`, but only when it is good enough to plant or
    /// collect from. The map can follow a rough fix; these two cannot.
    var actionableCoordinate: CLLocationCoordinate2D? {
        if isSimulating { return simulatedCoordinate }
        guard isPrecise, gpsAccuracy >= 0, gpsAccuracy <= Self.actionableAccuracy else { return nil }
        return gpsCoordinate
    }

    override init() {
        odometerMeters = UserDefaults.standard.double(forKey: "meadow.odometer")
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        // Walking, and allowed to idle when the phone is still: the point is a
        // seed you pass, not a trace of every step.
        manager.activityType = .fitness
        manager.pausesLocationUpdatesAutomatically = true
        authorizationStatus = manager.authorizationStatus
    }

    /// Whether this build may keep receiving locations in the background.
    ///
    /// Read from the bundle on purpose: the capability lives in the Info.plist,
    /// and a mismatch between what the code assumes and what shipped is exactly
    /// what crashed here.
    private static let declaresBackgroundLocation: Bool = {
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String]
        return modes?.contains("location") ?? false
    }()

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    /// The upgrade to "Always", which is what lets seeds be collected while
    /// Meadow is closed. iOS only offers it once when-in-use is already
    /// granted, so this is a second, later ask rather than part of the first.
    func requestAlwaysPermission() {
        manager.requestAlwaysAuthorization()
    }

    /// Called on every fix, on the main actor.
    ///
    /// Set by `AppModel`, so what happens on movement — the demo world being
    /// scattered, the feed's room resolving, seeds refetching — does not depend
    /// on any particular screen being mounted. It used to hang off Explore's
    /// `onChange`, which meant opening the app on the feed left it with no room
    /// and no world until you went and looked at the map.
    var onFix: ((CLLocationCoordinate2D) -> Void)?

    func startTracking() {
        manager.startUpdatingLocation()
        // A fix already in hand still counts as an arrival for whoever just
        // subscribed; `startUpdatingLocation` will not re-deliver it.
        if let coordinate = currentCoordinate { onFix?(coordinate) }
    }

    func stopTracking() {
        manager.stopUpdatingLocation()
    }

    // MARK: - Background session

    /// Holds background delivery open while an auto-collect session runs, and
    /// is what shows the system's location indicator while it does.
    private var backgroundActivity: CLBackgroundActivitySession?
    private var liveUpdates: Task<Void, Never>?
    /// When the stream last said the phone stopped moving. Cleared on the
    /// next moving fix.
    private var stationarySince: Date?

    /// Whether a background session is open.
    var isInBackgroundSession: Bool { backgroundActivity != nil }

    /// How long the phone may sit still before the session gives up. iOS
    /// pauses the stream on its own when you stop; this is the point where a
    /// pause becomes "the walk is over".
    static let stationaryLimit: TimeInterval = 30 * 60

    /// Called once when a background session has been still for
    /// `stationaryLimit`. The session owner ends things from there.
    var onBackgroundStall: (() -> Void)?

    /// Starts background location for an auto-collect session.
    ///
    /// `CLLocationUpdate.liveUpdates(.otherNavigation)` rather than the
    /// manager's `startUpdatingLocation`: it pauses itself when you stand
    /// still and resumes when you move, so an hour on a bench costs almost
    /// nothing. Fixes go through `ingest`, the same path as every other fix,
    /// so collecting needs nothing new.
    func beginBackgroundSession() {
        guard backgroundActivity == nil else { return }
        backgroundActivity = CLBackgroundActivitySession()
        stationarySince = nil
        applyBackgroundAllowance()
        liveUpdates = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.otherNavigation) {
                    guard let self, !Task.isCancelled else { return }
                    if update.stationary {
                        let since = self.stationarySince ?? .now
                        self.stationarySince = since
                        if Date.now.timeIntervalSince(since) >= Self.stationaryLimit {
                            self.onBackgroundStall?()
                            return
                        }
                    } else {
                        self.stationarySince = nil
                    }
                    if let location = update.location { self.ingest(location) }
                }
            } catch {
                // The stream ends on its own when authorization goes away; the
                // session carries on in the foreground regardless.
            }
        }
    }

    /// Stops background location. Foreground tracking carries on as before.
    func endBackgroundSession() {
        liveUpdates?.cancel()
        liveUpdates = nil
        backgroundActivity?.invalidate()
        backgroundActivity = nil
        stationarySince = nil
        applyBackgroundAllowance()
    }

    /// The manager keeps delivering in the background only during a session,
    /// with "Always", and when the bundle declares the mode.
    private func applyBackgroundAllowance() {
        manager.allowsBackgroundLocationUpdates = isInBackgroundSession
            && authorizationStatus == .authorizedAlways
            && Self.declaresBackgroundLocation
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            // Background delivery needs both "Always" *and* the background mode
            // declared in the bundle. CoreLocation raises rather than returns
            // when the mode is missing, and since authorization is re-reported
            // on every launch, that exception made the app unopenable — so this
            // asks the bundle rather than assuming the build is configured.
            //
            // Only while an auto-collect session runs, though. Outside one,
            // Meadow stops hearing about you the moment it leaves the screen.
            self.applyBackgroundAllowance()
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.startTracking()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.ingest(location) }
    }

    /// One real fix, from whichever source delivered it: the manager in the
    /// foreground, or the live-updates stream during a background session.
    /// Both can report the same fix; the odometer's jitter floor absorbs that.
    private func ingest(_ location: CLLocation) {
        gpsCoordinate = location.coordinate
        gpsAccuracy = location.horizontalAccuracy
        guard !isSimulating else { return }
        onFix?(location.coordinate)
        if let last = lastOdometerLocation {
            let delta = location.distance(from: last)
            // Ignore GPS jitter and vehicle-speed jumps.
            if delta > 2 && delta < 120 {
                odometerMeters += delta
                UserDefaults.standard.set(odometerMeters, forKey: "meadow.odometer")
                distanceLog?.record(delta)
            }
        }
        lastOdometerLocation = location
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Non-fatal: keep last fix; simulator covers the no-GPS case.
    }

    // MARK: - Walk simulator (dev)

    /// Wanders toward random points ~400m away at a brisk walk, updating a few
    /// times a second. Discovery, auto-collect and refetch logic all react to
    /// it exactly as they would to real movement.
    func startSimulation() {
        guard !isSimulating else { return }
        let start = gpsCoordinate ?? MockFixtures.torontoAnchor
        simulatedCoordinate = start
        pickNewSimulationTarget()
        isSimulating = true
        onFix?(start)

        simulationTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.simulationTick()
            }
        }
    }

    func stopSimulation() {
        simulationTimer?.invalidate()
        simulationTimer = nil
        isSimulating = false
        simulatedCoordinate = nil
        simulationTarget = nil
    }

    private func simulationTick() {
        guard let current = simulatedCoordinate else { return }
        guard let target = simulationTarget else { pickNewSimulationTarget(); return }

        let currentLoc = CLLocation(latitude: current.latitude, longitude: current.longitude)
        let targetLoc = CLLocation(latitude: target.latitude, longitude: target.longitude)
        let remaining = currentLoc.distance(from: targetLoc)

        // ~2 m per tick ≈ 8 m/s: fast walk / slow jog, good for testing.
        let step: Double = 2.0
        if remaining <= step {
            simulatedCoordinate = target
            pickNewSimulationTarget()
            return
        }
        let fraction = step / remaining
        simulatedCoordinate = CLLocationCoordinate2D(
            latitude: current.latitude + (target.latitude - current.latitude) * fraction,
            longitude: current.longitude + (target.longitude - current.longitude) * fraction)
        odometerMeters += step
        distanceLog?.record(step)
        if let coordinate = simulatedCoordinate { onFix?(coordinate) }
    }

    private func pickNewSimulationTarget() {
        guard let current = simulatedCoordinate else { return }
        let bearing = Double.random(in: 0..<(2 * .pi))
        let distance = Double.random(in: 250...450)
        simulationTarget = MockFixtures.offset(current,
                                               east: cos(bearing) * distance,
                                               north: sin(bearing) * distance)
    }
}
