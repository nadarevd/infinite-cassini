import CoreLocation
import UIKit

/// The lifecycle beats playing on the map now, and the seeds that have left
/// the data but are still sinking or fading. `AppModel` reports every change
/// to the map's seeds here; `MarkerLifecycle` decides what plays.
@MainActor @Observable
final class MarkerBeats {
    private(set) var beats: [UUID: MarkerBeat] = [:]
    /// Gone from the data, still drawn until their leave beat ends.
    private(set) var leaving: [Seed] = []

    /// Your plants on their way: seed ID → whether landing plays a haptic.
    @ObservationIgnored private var plants: [UUID: Bool] = [:]
    @ObservationIgnored private var lastLiveRing: Date?
    @ObservationIgnored var origin: () -> CLLocationCoordinate2D? = { nil }
    @ObservationIgnored var viewer: () -> UUID? = { nil }
    @ObservationIgnored var mode: () -> MarkerLifecycle.Mode = MarkerBeats.systemMode
    @ObservationIgnored var playHaptic: (MarkerHaptic) -> Void = MarkerBeats.play

    /// Call before your plant reaches the map. Auto-plant in the foreground
    /// plays the same beat without the haptic.
    func expectPlant(_ id: UUID, haptic: Bool) {
        plants[id] = haptic
    }

    /// The map's seeds changed from `old` to `new` (a fetch, a filter, a
    /// plant, a collect, a block). Not called for pans: they change no seeds.
    func seedsChanged(from old: [Seed], to new: [Seed], now: Date = .now) {
        let newIDs = Set(new.map(\.id))
        // A seed that left and came straight back plays its enter, not the leave.
        leaving.removeAll { newIDs.contains($0.id) }
        let mayRingLive = lastLiveRing.map { now.timeIntervalSince($0) >= MarkerLifecycle.liveInterval } ?? true
        let change = MarkerLifecycle.Change(old: old, new: new, origin: origin(), viewer: viewer(),
                                            plants: Set(plants.keys), mayRingLive: mayRingLive, now: now, mode: mode())
        let started = MarkerLifecycle.beats(for: change)
        let oldByID = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for (id, beat) in started {
            if beat.kind == .plantedLive { lastLiveRing = now }
            if beat.removesMarker, let seed = oldByID[id] { leaving.append(seed) }
            play(beat, for: id, plantHaptic: plants[id] ?? false)
        }
        // A plant that landed, or arrived while the map could not show it, is spent.
        for id in plants.keys where newIDs.contains(id) { plants[id] = nil }
    }

    /// The collect write failed: the pluck drops back.
    func collectFailed(_ id: UUID) {
        let mode = mode()
        guard mode != .still else { return }
        play(MarkerBeat(kind: .collectFailed, isReduced: mode == .reduced), for: id, plantHaptic: false)
    }

    private func play(_ beat: MarkerBeat, for id: UUID, plantHaptic: Bool) {
        beats[id] = beat
        if let cue = MarkerHaptic.cue(for: beat, plantHaptic: plantHaptic) {
            Task { [playHaptic] in
                try? await Task.sleep(for: .seconds(cue.after))
                playHaptic(cue.haptic)
            }
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(beat.delay + beat.duration))
            self?.finish(beat, for: id)
        }
    }

    private func finish(_ beat: MarkerBeat, for id: UUID) {
        guard beats[id]?.id == beat.id else { return }
        beats[id] = nil
        if beat.removesMarker { leaving.removeAll { $0.id == id } }
    }

    private static func systemMode() -> MarkerLifecycle.Mode {
        guard UIApplication.shared.applicationState == .active else { return .still }
        if UIAccessibility.isReduceMotionEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled { return .reduced }
        return .full
    }

    private static func play(_ haptic: MarkerHaptic) {
        switch haptic {
        case .soft: UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .reveal: UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7)
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .error: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}
