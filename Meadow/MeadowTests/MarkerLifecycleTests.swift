import XCTest
import CoreLocation
@testable import Meadow

/// Board 13's rules: waves nearest the person first, 35 ms apart, eight at
/// most; leaves first and farthest first; only data changes play anything.
@MainActor
final class MarkerLifecycleTests: XCTestCase {

    private let home = CLLocationCoordinate2D(latitude: 43.65905, longitude: -79.38245)
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func seed(north: Double, planter: UUID = UUID(), age: TimeInterval = 3_600,
                      expiresIn: TimeInterval = 3_600) -> Seed {
        let spot = MockFixtures.offset(home, east: 0, north: north)
        return Seed(id: UUID(), planterID: planter,
                    track: MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "T", artistName: "A"),
                    latitude: spot.latitude, longitude: spot.longitude,
                    createdAt: now.addingTimeInterval(-age), expiresAt: now.addingTimeInterval(expiresIn))
    }

    private func change(_ old: [Seed], _ new: [Seed], mode: MarkerLifecycle.Mode = .full,
                        plants: Set<UUID> = [], mayRingLive: Bool = true) -> [UUID: MarkerBeat] {
        MarkerLifecycle.beats(for: .init(old: old, new: new, origin: home, viewer: nil, plants: plants,
                                         mayRingLive: mayRingLive, now: now, mode: mode))
    }

    func testAWaveSproutsNearestThePersonFirst35msApart() {
        let far = seed(north: 300), near = seed(north: 20), middle = seed(north: 100)
        let beats = change([], [far, near, middle])
        XCTAssertEqual(beats[near.id]?.delay ?? -1, 0, accuracy: 1e-9)
        XCTAssertEqual(beats[middle.id]?.delay ?? -1, 0.035, accuracy: 1e-9)
        XCTAssertEqual(beats[far.id]?.delay ?? -1, 0.07, accuracy: 1e-9)
        check(beats.values.allSatisfy { $0.kind == .enter }, "every seed in a small wave sprouts")
    }

    func testPastEightTheWaveFadesTogetherInsideTheCap() {
        let seeds = (0..<12).map { seed(north: Double($0) * 10) }
        let beats = change([], seeds)
        let fades = seeds.dropFirst(8).compactMap { beats[$0.id] }
        check(seeds.prefix(8).allSatisfy { beats[$0.id]?.kind == .enter }, "the nearest eight sprout")
        check(fades.allSatisfy { $0.kind == .enterFade && $0.delay == fades[0].delay }, "the rest fade together")
        let ends = beats.values.map { $0.delay + $0.duration }
        check((ends.max() ?? 1) <= 0.6, "the whole wave ends inside 600 ms")
    }

    func testLeavesGoFirstFarthestFirstAndEntersWait80ms() {
        let near = seed(north: 10), far = seed(north: 200), newcomer = seed(north: 50)
        let beats = change([near, far], [newcomer])
        XCTAssertEqual(beats[far.id]?.delay ?? -1, 0, accuracy: 1e-9)
        XCTAssertEqual(beats[near.id]?.delay ?? -1, 0.015, accuracy: 1e-9)
        XCTAssertEqual(beats[newcomer.id]?.delay ?? -1, 0.08, accuracy: 1e-9)
        check(beats[far.id]?.removesMarker == true, "a leave ends with the marker gone")
    }

    func testMoreThanEightLeavesGoTogether() {
        let seeds = (0..<9).map { seed(north: Double($0) * 10) }
        check(change(seeds, []).values.allSatisfy { $0.delay == 0 }, "nine leaves fade at once")
    }

    func testAnExpiredSeedSinksAndAFilteredOneFades() {
        let expired = seed(north: 10, expiresIn: 0), filtered = seed(north: 20)
        let beats = change([expired, filtered], [])
        XCTAssertEqual(beats[expired.id]?.kind, .expire)
        XCTAssertEqual(beats[filtered.id]?.kind, .leave)
    }

    func testTheSameSeedsPlayNothing() {
        let seeds = [seed(north: 10), seed(north: 20)]
        var liked = seeds
        liked[0].isLikedByMe = true
        check(change(seeds, liked).isEmpty, "a like or a re-render is not a lifecycle change")
    }

    func testCollectingPlaysThePluckOnce() {
        let open = seed(north: 10)
        var collected = open
        collected.isCollectedByMe = true
        XCTAssertEqual(change([open], [collected])[open.id]?.kind, .collected)
        check(change([collected], [collected]).isEmpty, "a seed already collected stays still")
    }

    func testYourPlantAndOneLivePlantRing() {
        let mine = seed(north: 5), freshA = seed(north: 30, age: 5), freshB = seed(north: 40, age: 5)
        let old = [seed(north: 100)]
        let beats = change(old, old + [mine, freshA, freshB], plants: [mine.id])
        XCTAssertEqual(beats[mine.id]?.kind, .planted)
        XCTAssertEqual([freshA, freshB].filter { beats[$0.id]?.kind == .plantedLive }.count, 1)
        check(change(old, old + [freshA], mayRingLive: false)[freshA.id]?.kind == .enter,
              "inside two seconds of the last ring a live plant just sprouts")
        check(change([], [freshA])[freshA.id]?.kind == .enter, "the first load is a wave, not live plants")
    }

    func testReduceMotionFadesWithoutStaggerAndBackgroundPlaysNothing() {
        let seeds = (0..<3).map { seed(north: Double($0) * 10) }
        let reduced = change([], seeds, mode: .reduced)
        check(reduced.values.allSatisfy { $0.isReduced && $0.delay == 0 && $0.duration == 0.15 }, "150 ms fades")
        check(change([], seeds, mode: .still).isEmpty, "in the background the map just has them on return")
        let frame = MarkerBeatFrame(reduced[seeds[0].id], at: now.addingTimeInterval(0.075))
        XCTAssertEqual(frame.scale, 1)
        XCTAssertEqual(frame.opacity, 0.5, accuracy: 0.01)
        XCTAssertEqual(frame.ringOpacity, 0)
    }

    func testHapticsOnlyForYourOwnActions() {
        let planted = MarkerBeat(kind: .planted)
        XCTAssertEqual(MarkerHaptic.cue(for: planted, plantHaptic: true)?.haptic, .soft)
        XCTAssertEqual(MarkerHaptic.cue(for: planted, plantHaptic: true)?.after ?? 0, 0.14, accuracy: 1e-9)
        XCTAssertNil(MarkerHaptic.cue(for: planted, plantHaptic: false), "auto-plant lands quietly")
        let collected = MarkerHaptic.cue(for: MarkerBeat(kind: .collected), plantHaptic: false)
        XCTAssertEqual(collected?.after ?? 0, 0.12, accuracy: 1e-9)
        XCTAssertEqual(MarkerHaptic.cue(for: MarkerBeat(kind: .collectFailed), plantHaptic: false)?.haptic, .error)
        for kind in [MarkerBeat.Kind.enter, .leave, .expire, .plantedLive, .countPulse] {
            XCTAssertNil(MarkerHaptic.cue(for: MarkerBeat(kind: kind), plantHaptic: true))
        }
        let reduced = MarkerBeat(kind: .collected, isReduced: true)
        XCTAssertEqual(MarkerHaptic.cue(for: reduced, plantHaptic: false)?.haptic, .success,
                       "Reduce Motion keeps haptics")
    }

    func testFramesFollowTheBoard() {
        let start = now
        func frame(_ kind: MarkerBeat.Kind, _ time: Double) -> MarkerBeatFrame {
            MarkerBeatFrame(MarkerBeat(kind: kind, start: start), at: start.addingTimeInterval(time))
        }
        XCTAssertEqual(frame(.enter, 0).scale, 0.2, accuracy: 1e-6)
        XCTAssertEqual(frame(.enter, 0).opacity, 0)
        XCTAssertEqual(frame(.enter, 0.12).opacity, 1)
        XCTAssertEqual(frame(.leave, 0.2).opacity, 0, accuracy: 1e-6)
        XCTAssertEqual(frame(.leave, 0.2).scale, 0.85, accuracy: 1e-6)
        XCTAssertEqual(frame(.expire, 0.32).scale, 0.15, accuracy: 1e-6)
        XCTAssertEqual(frame(.planted, 0).seedY, -14)
        XCTAssertEqual(frame(.planted, 0.1).scale, 0, "the marker waits for the seed to land")
        let peak = stride(from: 0.18, through: 0.72, by: 0.005).map { frame(.planted, $0).scale }.max() ?? 0
        XCTAssertEqual(peak, 1.06, accuracy: 0.005)
        XCTAssertEqual(frame(.collected, 0.12).lift, -5, accuracy: 1e-6)
        check(frame(.collected, 0.5).sproutOpacity > 0, "the reward sprout rises")
        check(frame(.collectFailed, 0.5).sproutOpacity == 0, "a failed collect earns no sprout")
        XCTAssertEqual(frame(.countPulse, 0.12).countScale, 1.08, accuracy: 1e-6)
        XCTAssertEqual(MarkerBeatFrame(nil, at: now), MarkerBeatFrame())
    }

    func testAClusterSproutsWholeOrPulsesForAPlant() {
        let first = seed(north: 1), second = seed(north: 2)
        let wave = change([], [first, second])
        XCTAssertEqual(MarkerLifecycle.clusterBeat(SeedCluster(seeds: [first, second], coordinate: home), beats: wave)?.kind, .enter)
        let mine = seed(north: 3)
        let planted = change([first, second], [first, second, mine], plants: [mine.id])
        let pulse = MarkerLifecycle.clusterBeat(SeedCluster(seeds: [first, second, mine], coordinate: home), beats: planted)
        XCTAssertEqual(pulse?.kind, .countPulse)
        XCTAssertNil(MarkerLifecycle.clusterBeat(SeedCluster(seeds: [first, second], coordinate: home), beats: [:]))
    }

    /// Pans and zooms change no seeds, so they never reach `MarkerBeats`; a
    /// refetch that brings the same seeds back plays nothing either.
    func testOnlyDataChangesStartBeats() {
        let beats = MarkerBeats()
        beats.mode = { .full }
        beats.playHaptic = { _ in }
        let seeds = [seed(north: 10), seed(north: 20)]
        beats.seedsChanged(from: seeds, to: seeds, now: now)
        check(beats.beats.isEmpty, "the same seeds again play nothing")
        beats.seedsChanged(from: seeds, to: [seeds[0]], now: now)
        XCTAssertEqual(beats.beats[seeds[1].id]?.kind, .leave)
        XCTAssertEqual(beats.leaving.map(\.id), [seeds[1].id], "a leaving seed stays drawn until it is gone")
        beats.seedsChanged(from: [seeds[0]], to: seeds, now: now)
        check(beats.leaving.isEmpty, "a seed that comes straight back is not leaving")
    }

    func testYourPlantIsExpectedAndSpent() {
        let beats = MarkerBeats()
        beats.mode = { .full }
        beats.playHaptic = { _ in }
        let mine = seed(north: 5)
        beats.expectPlant(mine.id, haptic: true)
        beats.seedsChanged(from: [], to: [mine], now: now)
        XCTAssertEqual(beats.beats[mine.id]?.kind, .planted)
        beats.seedsChanged(from: [], to: [mine], now: now)
        XCTAssertEqual(beats.beats[mine.id]?.kind, .enter, "a plant lands once")
    }

    func testWholeKilometresDropTheZero() {
        let english = Locale(identifier: "en_US")
        XCTAssertEqual(NearestSeed(distanceMeters: 1_000, bearing: .north).distanceText(locale: english), "1 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 2_400, bearing: .north).distanceText(locale: english), "2.4 km")
        XCTAssertEqual(NearestSeed(distanceMeters: 400, bearing: .north).distanceText(locale: english), "400 m")
        XCTAssertEqual(NearestSeed(distanceMeters: 12_000, bearing: .north).distanceText(locale: english), "12 km")
        XCTAssertEqual(SeedCompass.speech(for: .pointing(NearestSeed(distanceMeters: 3_000, bearing: .north)),
                                          locale: english).value.hasPrefix("3 kilometres"), true)
    }
}
