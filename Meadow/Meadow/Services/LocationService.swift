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
            manager.allowsBackgroundLocationUpdates =
                status == .authorizedAlways && Self.declaresBackgroundLocation
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.startTracking()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            self.gpsCoordinate = location.coordinate
            if !self.isSimulating { self.onFix?(location.coordinate) }
            if !self.isSimulating {
                if let last = self.lastOdometerLocation {
                    let delta = location.distance(from: last)
                    // Ignore GPS jitter and vehicle-speed jumps.
                    if delta > 2 && delta < 120 {
                        self.odometerMeters += delta
                        UserDefaults.standard.set(self.odometerMeters, forKey: "meadow.odometer")
                        self.distanceLog?.record(delta)
                    }
                }
                self.lastOdometerLocation = location
            }
        }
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
