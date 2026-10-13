import CoreLocation
import SwiftUI

/// One lifecycle beat on one marker (Figma `Meadow/Markers` · 12, build
/// spec · 13): when it starts, what it is, and whether it is the reduced
/// (Reduce Motion, Low Power) opacity fade.
struct MarkerBeat: Equatable, Sendable {
    enum Kind: Hashable, Sendable {
        /// Sprouts about the terminal: scale 0.2 → 1, spring.
        case enter
        /// A wave's overflow past the eighth seed: opacity only.
        case enterFade
        /// Out of range, filtered out, blocked or undone.
        case leave
        /// The clock ran out: sinks into a faint soil ring.
        case expire
        /// Your own plant: the seed drops, the soil ring spreads, it sprouts.
        case planted
        /// Someone else's plant, seen arriving: soil ring, then sprout.
        case plantedLive
        /// Your collect: the pluck, then the reward sprout.
        case collected
        /// The collect write failed: the pluck drops back at full opacity.
        case collectFailed
        /// A plant inside a cluster: its count bubble pulses.
        case countPulse
    }

    var id = UUID()
    var kind: Kind
    /// Seconds after `start` the beat begins; the wave's stagger.
    var delay: Double = 0
    var start: Date = .now
    var isReduced = false

    /// Seconds from the beat's own start to its last frame.
    var duration: Double {
        if isReduced {
            switch kind {
            case .planted, .collected: return 0.2
            case .collectFailed, .countPulse: return 0
            default: return 0.15
            }
        }
        switch kind {
        case .enter: return 0.36
        case .enterFade: return 0.15
        case .leave: return 0.2
        case .expire: return 0.32
        case .planted: return 0.72
        case .plantedLive: return 0.42
        // 500 ms pluck plus the 400 ms reward sprout.
        case .collected: return 0.9
        case .collectFailed: return 0.3
        case .countPulse: return 0.24
        }
    }

    /// Leave and expire end with the marker gone.
    var removesMarker: Bool { kind == .leave || kind == .expire }
}

/// The haptic a beat plays, and when. Only your own actions play one.
enum MarkerHaptic: Equatable, Sendable {
    case soft, success, error

    /// Your plant lands at 140 ms; a collect plucks at 120 ms. Reduce Motion
    /// keeps the haptics but has no landing to wait for.
    static func cue(for beat: MarkerBeat, plantHaptic: Bool) -> (haptic: MarkerHaptic, after: Double)? {
        let lead = beat.isReduced ? 0 : 1.0
        switch beat.kind {
        case .planted where plantHaptic: return (.soft, beat.delay + 0.14 * lead)
        case .collected: return (.success, beat.delay + 0.12 * lead)
        case .collectFailed: return (.error, beat.delay)
        default: return nil
        }
    }
}

/// Which beats a change in the map's seeds plays. Pure: the map's data diff
/// goes in, beats come out. Pans and zooms never change the seeds, so they
/// never reach here, and a re-render is not a diff.
enum MarkerLifecycle {
    enum Mode: Equatable, Sendable {
        case full
        /// Reduce Motion or Low Power Mode: short opacity fades, no stagger.
        case reduced
        /// In the background: the final state is simply there on return.
        case still
    }

    static let enterStagger = 0.035
    static let leaveStagger = 0.015
    /// At most this many sprout or sink one after another; the rest fade together.
    static let waveCap = 8
    /// The whole enter wave, first sprout to last frame.
    static let waveSpan = 0.6
    /// Enters start this long after the leaves of the same change.
    static let enterAfterLeaves = 0.08
    /// Someone else's plant counts as live when it is this fresh.
    static let liveWindow: TimeInterval = 120
    /// At most one live-plant ring this often.
    static let liveInterval: TimeInterval = 2

    struct Change {
        var old: [Seed]
        var new: [Seed]
        /// Waves sort by distance from here: the person, when known.
        var origin: CLLocationCoordinate2D?
        var viewer: UUID?
        /// Your plants waiting to land, so they play `planted` rather than `enter`.
        var plants: Set<UUID> = []
        var mayRingLive = true
        var now: Date = .now
        var mode: Mode = .full
    }

    /// The beats for `change`, by seed ID.
    static func beats(for change: Change) -> [UUID: MarkerBeat] {
        guard change.mode != .still else { return [:] }
        let reduced = change.mode == .reduced
        let oldIDs = Set(change.old.map(\.id)), newIDs = Set(change.new.map(\.id))
        var beats: [UUID: MarkerBeat] = [:]
        func add(_ id: UUID, _ kind: MarkerBeat.Kind, delay: Double) {
            beats[id] = MarkerBeat(kind: kind, delay: reduced ? 0 : delay, start: change.now, isReduced: reduced)
        }

        let leaving = sorted(change.old.filter { !newIDs.contains($0.id) }, from: change.origin).reversed()
        for (index, seed) in leaving.enumerated() {
            add(seed.id, seed.expiresAt <= change.now ? .expire : .leave,
                delay: leaving.count <= waveCap ? Double(index) * leaveStagger : 0)
        }

        let entering = change.new.filter { !oldIDs.contains($0.id) }
        let offset = leaving.isEmpty ? 0 : enterAfterLeaves
        var wave: [Seed] = []
        var rang = !change.mayRingLive || change.old.isEmpty
        for seed in entering {
            if change.plants.contains(seed.id) {
                add(seed.id, .planted, delay: 0)
            } else if !rang, seed.planterID != change.viewer,
                      change.now.timeIntervalSince(seed.createdAt) < liveWindow {
                add(seed.id, .plantedLive, delay: offset)
                rang = true
            } else {
                wave.append(seed)
            }
        }
        for (index, seed) in sorted(wave, from: change.origin).enumerated() {
            let sprouts = index < waveCap
            // 35 ms apart, but the eighth starts by 240 ms so the wave ends by 600.
            add(seed.id, sprouts ? .enter : .enterFade,
                delay: offset + min(Double(min(index, waveCap - 1)) * enterStagger, waveSpan - 0.36))
        }

        let wasCollected = Set(change.old.filter(\.isCollectedByMe).map(\.id))
        let collected = change.new.filter {
            $0.isCollectedByMe && oldIDs.contains($0.id) && !wasCollected.contains($0.id)
        }
        for seed in collected {
            add(seed.id, .collected, delay: 0)
        }
        return beats
    }

    /// Nearest first. Without an origin, the order the server gave.
    private static func sorted(_ seeds: [Seed], from origin: CLLocationCoordinate2D?) -> [Seed] {
        guard let origin else { return seeds }
        return seeds.sorted { $0.distance(from: origin) < $1.distance(from: origin) }
    }

    /// A cluster's beat: its own enter or leave when every seed in it plays
    /// one (MapKit's split and merge are not beats), a count pulse when your
    /// or a live plant lands inside it, otherwise nothing.
    static func clusterBeat(_ seeds: [Seed], beats: [UUID: MarkerBeat]) -> MarkerBeat? {
        let own = seeds.compactMap { beats[$0.id] }
        guard !own.isEmpty else { return nil }
        let wholeKinds: Set<MarkerBeat.Kind> = [.enter, .enterFade, .leave, .expire]
        if own.count == seeds.count, let first = own.min(by: { $0.delay < $1.delay }),
           wholeKinds.contains(first.kind) {
            return first
        }
        guard var plant = own.first(where: { $0.kind == .planted || $0.kind == .plantedLive }) else { return nil }
        plant.kind = .countPulse
        // The pulse lands with the seed.
        plant.delay += plant.isReduced ? 0 : 0.14
        return plant
    }
}
