import Foundation
import CoreLocation
import Observation

/// Runs `AutoPlantRule` against what the Music app is playing and remembers
/// which play it already handled. The plant itself is passed in, so tests can
/// succeed or fail it without a backend.
@MainActor
@Observable
final class AutoPlanter {

    /// One auto-plant that went through. The UI shows an Undo toast for it
    /// when it happened in the foreground; a background one was already told
    /// by a local notification.
    struct Planted: Identifiable, Equatable {
        let id = UUID()
        let seedID: UUID?
        let title: String
        let artist: String
        let inBackground: Bool
    }

    /// The latest auto-plant. Observe this for the Undo toast.
    private(set) var lastPlanted: Planted?

    /// Background plants on the current walk, newest first, so the third
    /// one folds the notifications into one.
    private(set) var walkPlants: [Planted] = []
    private var walk: Date?

    private var handled: AutoPlantRule.Play?
    private var isPlanting = false
    private var timer: Timer?

    #if DEBUG
    /// Stands in for the Music app on the simulator, which has no playback.
    /// Set by the `MEADOW_AUTOPLANT` launch flag; see `AppModel+AutoPlant`.
    var simulatedListening: (() -> AutoPlantRule.Listening)?
    #endif

    /// Decides once and plants if the rule says so. Returns the decision, or
    /// nil when nothing is playing or a plant is already in flight.
    @discardableResult
    func evaluate(_ listening: AutoPlantRule.Listening?, in surroundings: AutoPlantRule.Surroundings,
                  inBackground: Bool,
                  plant: (AutoPlantRule.Listening) async -> Seed?) async -> AutoPlantRule.Decision? {
        guard !isPlanting else { return nil }
        guard let listening else {
            handled = AutoPlantRule.remember(nil, decision: nil, previous: handled)
            return nil
        }
        let decision = AutoPlantRule.decide(listening, in: surroundings, lastHandled: handled)
        // Before the await, so a tick arriving mid-plant sees this play handled.
        handled = AutoPlantRule.remember(listening, decision: decision, previous: handled)
        guard case .plant = decision else { return decision }
        isPlanting = true
        defer { isPlanting = false }
        if let seed = await plant(listening) {
            lastPlanted = Planted(seedID: seed.id, title: listening.title,
                                  artist: listening.artist, inBackground: inBackground)
        }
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
