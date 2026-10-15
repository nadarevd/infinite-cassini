import Foundation
import CoreLocation
import os

/// Runs `AutoPlantRule` against what the Music app is playing and remembers
/// which play it already handled. The plant itself is passed in, so tests can
/// succeed or fail it without a backend.
@MainActor
final class AutoPlanter {

    /// One auto-plant that went through: a toast with Undo in the
    /// foreground, a local notification in the background.
    struct Planted: Equatable {
        let seedID: UUID?
        let title: String
        let artist: String
        let inBackground: Bool
    }

    /// Background plants on the current walk, newest first, so the third
    /// one folds the notifications into one.
    private(set) var walkPlants: [Planted] = []
    private var walk: Date?
    /// Background plants per day, for `AutoPlantRule.backgroundDailyCap`.
    private var backgroundDay: (day: Date, count: Int)?

    func backgroundPlants(on now: Date = .now) -> Int {
        guard let backgroundDay, Calendar.current.isDate(backgroundDay.day, inSameDayAs: now) else { return 0 }
        return backgroundDay.count
    }

    func countBackgroundPlant(on now: Date = .now) {
        backgroundDay = (now, backgroundPlants(on: now) + 1)
    }

    private var handled: AutoPlantRule.Play?
    private var sighting: AutoPlantRule.Sighting?
    private var isPlanting = false
    private var timer: Timer?

    #if DEBUG
    /// Stands in for the Music app on the simulator, which has no playback.
    /// Set by the `MEADOW_AUTOPLANT` launch flag; see `AppModel+AutoPlant`.
    var simulatedListening: (() -> AutoPlantRule.Listening)?

    private static let log = Logger(subsystem: "com.dnadarevic.Meadow", category: "auto-plant")
    private var lastLogged: (decision: AutoPlantRule.Decision, storeID: String?)?

    /// Logs a decision only when it or the song changed, since the timer asks
    /// every few seconds. Skips at .debug, plants at .info.
    func logIfChanged(_ decision: AutoPlantRule.Decision?, storeID: String?) {
        guard let decision else { return }
        if let last = lastLogged, last.decision == decision, last.storeID == storeID { return }
        lastLogged = (decision, storeID)
        let text = String(describing: decision)
        switch decision {
        case .plant: Self.log.info("auto-plant: \(text, privacy: .public)")
        case .skip: Self.log.debug("auto-plant: \(text, privacy: .public) song=\(storeID ?? "-", privacy: .public)")
        }
    }
    #endif

    /// Decides once and plants if the rule says so. Returns the decision, or
    /// nil when nothing is playing or a plant is already in flight.
    @discardableResult
    func evaluate(_ reading: AutoPlantRule.Listening?, in surroundings: AutoPlantRule.Surroundings,
                  now: Date = .now,
                  plant: (AutoPlantRule.Listening) async -> Void) async -> AutoPlantRule.Decision? {
        guard !isPlanting else { return nil }
        guard let reading else {
            sighting = nil
            handled = AutoPlantRule.remember(nil, decision: nil, previous: handled)
            return nil
        }
        sighting = AutoPlantRule.sight(reading, previous: sighting, now: now)
        let listening = AutoPlantRule.seen(reading, in: sighting, now: now)
        let decision = AutoPlantRule.decide(listening, in: surroundings, lastHandled: handled, now: now)
        // Before the await, so a tick arriving mid-plant sees this play handled.
        handled = AutoPlantRule.remember(listening, decision: decision, previous: handled)
        guard case .plant = decision else { return decision }
        isPlanting = true
        defer { isPlanting = false }
        await plant(listening)
        return decision
    }

    /// Adds a background plant to its walk and returns the walk so far. A
    /// different walk (another collect session) starts over.
    func recordBackgroundPlant(_ planted: Planted, walk: Date?) -> [Planted] {
        if walk != self.walk {
            walkPlants = []
            self.walk = walk
        }
        walkPlants.insert(planted, at: 0)
        return walkPlants
    }

    /// An undone plant leaves its walk.
    func forgetWalkPlant(seedID: UUID) {
        walkPlants.removeAll { $0.seedID == seedID }
    }

    /// The light foreground timer. The system player posts nothing as time
    /// passes, so crossing the 30 second mark needs something to look.
    func startTicking(every interval: TimeInterval = 5, _ tick: @escaping @MainActor () -> Void) {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: interval, repeats: true) { _ in
            MainActor.assumeIsolated { tick() }
        }
        timer.tolerance = interval / 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stopTicking() {
        timer?.invalidate()
        timer = nil
    }
}
