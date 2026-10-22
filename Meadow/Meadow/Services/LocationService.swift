import Foundation
import CoreLocation
import Observation
import OSLog
import UIKit
import ActivityKit

/// Single source of truth for "where is the player right now".
/// Wraps CoreLocation, tracks a session odometer for quests/stats, and offers
/// a dev walk simulator (the sound-seed "flask button", reborn) so the whole
/// discovery loop can be tested from a couch.
@MainActor
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {

    private let manager = CLLocationManager()

    /// Diagnostics for the location arrow that stays after leaving Meadow.
    /// Filter: subsystem com.dnadarevic.Meadow, category location.
    nonisolated static let log = Logger(subsystem: "com.dnadarevic.Meadow", category: "location")

    static var appState: String {
        switch UIApplication.shared.applicationState {
        case .active: "active"
        case .inactive: "inactive"
        case .background: "background"
        @unknown default: "unknown"
        }
    }

    /// Logs one public line with the app state appended.
    static func note(_ message: String) {
        log.notice("\(message, privacy: .public) state=\(appState, privacy: .public)")
    }

    /// Believed state of `startUpdatingLocation`, for the logs only.
    private var updatesRunning = false
    private var lastFixLog = Date.distantPast

    private func start(_ reason: String, caller: String = #function) {
        Self.note("startUpdatingLocation caller=\(caller) reason=\(reason)")
        updatesRunning = true
        manager.startUpdatingLocation()
    }

    private func stop(_ reason: String, caller: String = #function) {
        Self.note("stopUpdatingLocation caller=\(caller) reason=\(reason)")
        updatesRunning = false
        manager.stopUpdatingLocation()
    }

    /// Real GPS fix (nil until the first update).
    private(set) var gpsCoordinate: CLLocationCoordinate2D?
    /// `.notDetermined` until the first delegate report, which iOS sends
    /// right after the delegate is set. Read it through `knownAuthorization`
    /// where the placeholder must not count as an answer.
    private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    private(set) var isAuthorizationKnown = false

    /// The authorization, or nil before iOS has reported it.
    var knownAuthorization: CLAuthorizationStatus? {
        isAuthorizationKnown ? authorizationStatus : nil
    }

    /// Meters walked while the app is open (persists across launches).
    private(set) var odometerMeters: Double
    private var lastOdometerLocation: CLLocation?
    /// Where distance goes for charting. Set by AppModel at startup.
    weak var distanceLog: DistanceLog?

    // Simulation (Debug only: a Release build has no walk simulator)
    #if DEBUG
    private(set) var isSimulating = false
    private var simulatedCoordinate: CLLocationCoordinate2D?
    private var simulationTarget: CLLocationCoordinate2D?
    private var simulationTimer: Timer?
    #endif
    /// Speed and fix rate of the walk simulator, and the map's follow
    /// animation. Changes apply to the next fix.
    var walkPace = WalkPace.standard {
        didSet {
            #if DEBUG
            if walkPace.interval != oldValue.interval, isSimulating { scheduleSimulationTimer() }
            #endif
        }
    }

    /// What the rest of the app should treat as the user's position.
    var currentCoordinate: CLLocationCoordinate2D? {
        #if DEBUG
        isSimulating ? simulatedCoordinate : gpsCoordinate
        #else
        gpsCoordinate
        #endif
    }

    /// How far off the last real fix may be, in metres (negative: invalid).
    private(set) var gpsAccuracy: CLLocationAccuracy = -1

    /// The worst fix that may plant or collect. The collect radius is tens of
    /// metres, so a fix that could be off by more decides nothing.
    static let actionableAccuracy: CLLocationAccuracy = 50

    /// False when Precise Location is off for Meadow. Then every fix is
    /// kilometres wide, and planting or collecting from it would put a seed
    /// in the wrong neighbourhood or hand one over that nobody walked to.
    /// Cached from the delegate: the manager's getter asks locationd
    /// synchronously, and this is read on every fix.
    private(set) var isPrecise = false

    /// `currentCoordinate`, but only when it is good enough to plant or
    /// collect from. The map can follow a rough fix; these two cannot.
    var actionableCoordinate: CLLocationCoordinate2D? {
        #if DEBUG
        if isSimulating { return simulatedCoordinate }
        #endif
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
        // Shown only for background auto-plant (`applyBackgroundAllowance`);
        // auto-collect has its Live Activity instead.
        manager.showsBackgroundLocationIndicator = false
        Self.note("init showsBackgroundLocationIndicator=false"
                  + " allowsBackgroundLocationUpdates=\(manager.allowsBackgroundLocationUpdates)")
        // No `manager.authorizationStatus` here: it waits on a synchronous
        // reply from locationd, and a slow one kept launch on a white screen
        // for minutes. The delegate reports it moments after this returns.
        // Ending stale background sessions waits for that report too: creating
        // a CLBackgroundActivitySession before authorization is decided makes
        // iOS show the location prompt over the welcome screen (5.1.1).
        isForeground = UIApplication.shared.applicationState != .background
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(enteredBackground),
                           name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(enteringForeground),
                           name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    /// Builds up to 0.1.0 held a `CLBackgroundActivitySession` and iterated
    /// `CLLocationUpdate.liveUpdates`, which CoreLocation keeps across exits
    /// and relaunches the app for. Resuming the session and invalidating it at
    /// once ends it for good (CLBackgroundActivitySession.h, `invalidate`).
    /// Live updates need nothing: never asking again stops them
    /// (CLLocationUpdater.h, "CoreLocation will automatically stop the flow").
    private var endedOlderSessions = false

    private static func endSessionsFromOlderBuilds() {
        note("stale CLBackgroundActivitySession: created and invalidated")
        CLBackgroundActivitySession().invalidate()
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

    func requestPermission(caller: String = #function, file: String = #fileID, line: Int = #line) {
        #if DEBUG
        // The quest frames and the funnel walk are recordings on a simulated
        // position; the system prompt would cover them.
        if Autopilot.questsFrame != nil || Autopilot.scene == .funnel { return }
        #endif
        Self.note("requestWhenInUseAuthorization from \(file):\(line) \(caller)")
        // iOS shows the prompt only while undecided; any other ask is silent.
        if authorizationStatus == .notDetermined { prompted("when_in_use") }
        manager.requestWhenInUseAuthorization()
    }

    /// The upgrade to "Always", which is what lets seeds be collected while
    /// Meadow is closed. iOS only offers it once when-in-use is already
    /// granted, so this is a second, later ask rather than part of the first.
    func requestAlwaysPermission(caller: String = #function, file: String = #fileID, line: Int = #line) {
        Self.note("requestAlwaysAuthorization from \(file):\(line) \(caller)")
        if authorizationStatus == .authorizedWhenInUse { prompted("always") }
        manager.requestAlwaysAuthorization()
    }

    /// A permission prompt and its answer, for the funnel's analytics:
    /// `granted` is nil when the prompt was shown, then true or false.
    var onPrompt: ((_ level: String, _ granted: Bool?) -> Void)?
    private var promptLevel: String?

    private func prompted(_ level: String) {
        promptLevel = level
        onPrompt?(level, nil)
    }

    /// Called on every fix, on the main actor.
    ///
    /// Set by `AppModel`, so what happens on movement — the demo world being
    /// scattered, the feed's room resolving, seeds refetching — does not depend
    /// on any particular screen being mounted. It used to hang off Explore's
    /// `onChange`, which meant opening the app on the feed left it with no room
    /// and no world until you went and looked at the map.
    var onFix: ((CLLocationCoordinate2D) -> Void)?

    /// Foreground updates only, unless an auto-collect session runs.
    nonisolated static func mayTrack(isForeground: Bool, inBackgroundSession: Bool) -> Bool {
        isForeground || inBackgroundSession
    }

    /// Someone asked for tracking; it runs whenever `mayTrack` allows.
    private var wantsTracking = false
    /// Not `.background`: a normal launch is still `.inactive` when the first
    /// authorization report arrives.
    private var isForeground = true

    @objc private func enteredBackground() {
        Self.note("didEnterBackground")
        isForeground = false
        // Before `applyTracking`, so a feature that wants background location
        // claims it before updates would stop.
        onLeavingForeground?()
        applyBackgroundAllowance()
        applyTracking()
        let activities = ActivityKit.Activity<CollectActivityAttributes>.activities.count
        Self.note("background summary isInBackgroundSession=\(isInBackgroundSession)"
                  + " allowsBackgroundLocationUpdates=\(manager.allowsBackgroundLocationUpdates)"
                  + " updatesRunning=\(updatesRunning) wantsTracking=\(wantsTracking)"
                  + " auth=\(authorizationStatus.rawValue) liveActivities=\(activities)")
    }

    @objc private func enteringForeground() {
        Self.note("willEnterForeground")
        isForeground = true
        applyBackgroundAllowance()
        applyTracking()
    }

    /// Called as Meadow enters the background, before tracking is re-decided.
    var onLeavingForeground: (() -> Void)?

    private func applyTracking() {
        if wantsTracking, Self.mayTrack(isForeground: isForeground, inBackgroundSession: isInBackgroundSession) {
            start("applyTracking: wanted and allowed")
        } else if !isInBackgroundSession {
            stop("applyTracking: not wanted or not allowed")
        }
    }

    func startTracking(caller: String = #function, file: String = #fileID, line: Int = #line) {
        Self.note("startTracking from \(file):\(line) \(caller) isForeground=\(isForeground)")
        wantsTracking = true
        guard Self.mayTrack(isForeground: isForeground, inBackgroundSession: isInBackgroundSession) else { return }
        start("startTracking")
        // A fix already in hand still counts as an arrival for whoever just
        // subscribed; `startUpdatingLocation` will not re-deliver it.
        if let coordinate = currentCoordinate { onFix?(coordinate) }
    }

    func stopTracking(caller: String = #function, file: String = #fileID, line: Int = #line) {
        Self.note("stopTracking from \(file):\(line) \(caller)")
        wantsTracking = false
        applyTracking()
    }

    // MARK: - Background session

    /// Why location keeps running with the app closed. Each is opt-in, needs
    /// "Always", and exists only for its own feature (Guideline 2.5.4).
    enum BackgroundReason: Hashable {
        /// A timed auto-collect session, shown by its Live Activity.
        case collect
        /// Meadow+ background auto-plant, shown by the blue location pill.
        case autoPlant
    }

    private var backgroundReasons: Set<BackgroundReason> = []

    /// True while some feature wants fixes with the app closed.
    var isInBackgroundSession: Bool { !backgroundReasons.isEmpty }
    func isInBackgroundSession(for reason: BackgroundReason) -> Bool { backgroundReasons.contains(reason) }
    /// When the current stretch of background location began, so a walk's
    /// auto-plant notifications group together.
    private(set) var backgroundSince: Date?

    /// When the phone last really moved. The session owner ends a session
    /// that has been still too long.
    private(set) var stillness = StillnessClock(now: .now)

    /// Keeps the manager delivering in the background.
    ///
    /// Deliberately not `CLBackgroundActivitySession` or
    /// `CLLocationUpdate.liveUpdates`: both let CoreLocation relaunch Meadow in
    /// the background after it was closed, which kept the pill up for a day.
    /// Standard updates with "Always" and `allowsBackgroundLocationUpdates`
    /// keep the process running while it lives and die with it.
    func beginBackgroundSession(_ reason: BackgroundReason = .collect,
                                caller: String = #function, file: String = #fileID, line: Int = #line) {
        Self.note("beginBackgroundSession \(reason) from \(file):\(line) \(caller) already=\(backgroundReasons)")
        guard !backgroundReasons.contains(reason) else { return }
        if backgroundReasons.isEmpty {
            stillness = StillnessClock(now: .now)
            backgroundSince = .now
        }
        backgroundReasons.insert(reason)
        #if DEBUG
        AutoPlantDiagnostics.shared.sessionStarted("\(reason)")
        #endif
        applyBackgroundAllowance()
        start("beginBackgroundSession \(reason)")
    }

    /// Stops background location for `reason`. Foreground tracking, and any
    /// other reason, carry on as before.
    func endBackgroundSession(_ reason: BackgroundReason = .collect,
                              caller: String = #function, file: String = #fileID, line: Int = #line) {
        Self.note("endBackgroundSession \(reason) from \(file):\(line) \(caller) was=\(backgroundReasons)")
        guard backgroundReasons.remove(reason) != nil else { return }
        #if DEBUG
        AutoPlantDiagnostics.shared.sessionEnded("\(reason) from \(caller)")
        #endif
        if backgroundReasons.isEmpty { backgroundSince = nil }
        applyBackgroundAllowance()
        applyTracking()
    }

    /// Whether the Music app is playing, as auto-plant last read it. Only
    /// auto-plant's own background stretch looks at it.
    private var musicPlaying = true

    /// Auto-plant alone needs a precise fix only while a song plays; between
    /// songs a rough fix keeps Meadow awake to notice the next one at a
    /// fraction of the battery.
    func setMusicPlaying(_ playing: Bool) {
        guard playing != musicPlaying else { return }
        musicPlaying = playing
        applyBackgroundAllowance()
    }

    /// The accuracy and distance filter for the reasons running. Pure, for
    /// tests.
    nonisolated static func backgroundPrecision(reasons: Set<BackgroundReason>, musicPlaying: Bool)
        -> (accuracy: CLLocationAccuracy, distanceFilter: CLLocationDistance) {
        if reasons == [.autoPlant], !musicPlaying { return (kCLLocationAccuracyHundredMeters, 50) }
        return (kCLLocationAccuracyBest, 5)
    }

    /// The manager keeps delivering in the background only during a session,
    /// with "Always", and when the bundle declares the mode.
    private func applyBackgroundAllowance() {
        let background = isInBackgroundSession
            && authorizationStatus == .authorizedAlways
            && Self.declaresBackgroundLocation
        manager.allowsBackgroundLocationUpdates = background
        // A paused manager never resumes in the background, so a session keeps
        // it running and ends itself on `StillnessClock` instead.
        manager.pausesLocationUpdatesAutomatically = !background
        // Honest: background auto-plant has no Live Activity, so the blue
        // pill is what says Meadow is using location.
        manager.showsBackgroundLocationIndicator = background && backgroundReasons.contains(.autoPlant)
        let precision = Self.backgroundPrecision(reasons: background ? backgroundReasons : [],
                                                 musicPlaying: musicPlaying || isForeground)
        manager.desiredAccuracy = precision.accuracy
        manager.distanceFilter = precision.distanceFilter
        Self.note("allowsBackgroundLocationUpdates=\(background) pausesAutomatically=\(!background)"
                  + " showsBackgroundLocationIndicator=\(manager.showsBackgroundLocationIndicator)"
                  + " accuracy=\(precision.accuracy) reasons=\(backgroundReasons) auth=\(authorizationStatus.rawValue)")
    }

    /// Called on the main actor whenever authorization changes, including
    /// the report every launch starts with.
    var onAuthorizationChange: ((CLAuthorizationStatus) -> Void)?

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        let precise = manager.accuracyAuthorization == .fullAccuracy
        Task { @MainActor in
            Self.note("didChangeAuthorization status=\(status.rawValue) precise=\(precise)")
            self.authorizationStatus = status
            self.isAuthorizationKnown = true
            self.isPrecise = precise
            // Background delivery needs both "Always" *and* the background mode
            // declared in the bundle. CoreLocation raises rather than returns
            // when the mode is missing, and since authorization is re-reported
            // on every launch, that exception made the app unopenable — so this
            // asks the bundle rather than assuming the build is configured.
            //
            // Only while an auto-collect session runs, though. Outside one,
            // Meadow stops hearing about you the moment it leaves the screen.
            self.applyBackgroundAllowance()
            self.onAuthorizationChange?(status)
            if let level = self.promptLevel, status != .notDetermined,
               level == "when_in_use" || status != .authorizedWhenInUse {
                self.promptLevel = nil
                let granted = level == "always" ? status == .authorizedAlways
                    : status == .authorizedWhenInUse || status == .authorizedAlways
                self.onPrompt?(level, granted)
            }
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                if !self.endedOlderSessions {
                    self.endedOlderSessions = true
                    Self.endSessionsFromOlderBuilds()
                }
                self.startTracking()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.ingest(location) }
    }

    /// One real fix from the manager, in the foreground or during a
    /// background session.
    private func ingest(_ location: CLLocation) {
        if location.timestamp.timeIntervalSince(lastFixLog) >= 10 {
            lastFixLog = location.timestamp
            Self.note("fix acc=\(location.horizontalAccuracy) session=\(isInBackgroundSession)")
        }
        #if DEBUG
        AutoPlantDiagnostics.shared.fix(accuracy: location.horizontalAccuracy, inSession: isInBackgroundSession)
        #endif
        stillness.record(location)
        gpsCoordinate = location.coordinate
        gpsAccuracy = location.horizontalAccuracy
        #if DEBUG
        guard !isSimulating else { return }
        #endif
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

    #if DEBUG

    /// Wanders toward random waypoints at `walkPace`, one fix per interval.
    /// Discovery, auto-collect and refetch logic all react to it exactly as
    /// they would to real movement.
    func startSimulation() {
        guard !isSimulating else { return }
        let start = gpsCoordinate ?? MockFixtures.torontoAnchor
        simulatedCoordinate = start
        pickNewSimulationTarget()
        isSimulating = true
        onFix?(start)
        scheduleSimulationTimer()
    }

    func stopSimulation() {
        simulationTimer?.invalidate()
        simulationTimer = nil
        isSimulating = false
        simulatedCoordinate = nil
        simulationTarget = nil
    }

    #if DEBUG
    /// Puts the simulated walker exactly at `coordinate`, for autopilot walks
    /// that must take the same path every take.
    func debugPlace(at coordinate: CLLocationCoordinate2D) {
        simulationTimer?.invalidate()
        simulationTimer = nil
        isSimulating = true
        simulatedCoordinate = coordinate
        simulationTarget = nil
        onFix?(coordinate)
    }
    #endif

    private func scheduleSimulationTimer() {
        simulationTimer?.invalidate()
        simulationTimer = Timer.scheduledTimer(withTimeInterval: walkPace.interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.simulationTick()
            }
        }
    }

    private func simulationTick() {
        guard let current = simulatedCoordinate else { return }
        guard let target = simulationTarget else { pickNewSimulationTarget(); return }
        let step = WalkPace.advance(from: current, toward: target, meters: walkPace.stepMeters)
        simulatedCoordinate = step.coordinate
        if step.arrived { pickNewSimulationTarget() }
        odometerMeters += step.moved
        distanceLog?.record(step.moved)
        onFix?(step.coordinate)
    }

    private func pickNewSimulationTarget() {
        guard let current = simulatedCoordinate else { return }
        let bearing = Double.random(in: 0..<(2 * .pi))
        let distance = walkPace.waypointDistance(random: .random(in: 0...1))
        simulationTarget = MockFixtures.offset(current,
                                               east: cos(bearing) * distance,
                                               north: sin(bearing) * distance)
    }
    #endif
}

/// When the phone last moved for real.
///
/// GPS wanders by tens of metres on a phone lying on a table, so only leaving
/// a circle around where it settled counts as moving.
struct StillnessClock {
    static let radius: CLLocationDistance = 100

    private var anchor: CLLocation?
    private(set) var movedAt: Date

    init(now: Date) { movedAt = now }

    mutating func record(_ location: CLLocation) {
        if let anchor, location.distance(from: anchor) < Self.radius { return }
        anchor = location
        movedAt = max(movedAt, location.timestamp)
    }
}
