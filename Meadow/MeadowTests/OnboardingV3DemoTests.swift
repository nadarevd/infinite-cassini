import CoreLocation
import XCTest
@testable import Meadow

/// Onboarding v3's demo world, beats 2 to 5: the walk, reveal, collect, song.
@MainActor
final class OnboardingV3DemoTests: XCTestCase {

    // MARK: - Demo world (beats 2 to 5)

    func testWalkNeedsATargetAndCountsDown() {
        var demo = OnboardingV3Demo()
        XCTAssertFalse(demo.walk(seconds: 1), "nothing targeted, nothing to walk to")
        XCTAssertEqual(demo.remaining, OnboardingV3Demo.walkStart)
        demo.targetNearest()
        XCTAssertEqual(demo.targetID, demo.seeds.first?.id)
        demo.walk(seconds: 1)
        XCTAssertEqual(demo.remaining, 500 - OnboardingV3Demo.walkSpeed, accuracy: 0.001)
        XCTAssertEqual(demo.walkProgress, OnboardingV3Demo.walkSpeed / 450, accuracy: 0.001)
        XCTAssertNotNil(demo.walker(), "a target gives the walker a place")
    }

    func testTargetHoldsOnceWalkingBegins() {
        var demo = OnboardingV3Demo()
        let first = demo.seeds[0].id, second = demo.seeds[1].id
        demo.target(second)
        XCTAssertEqual(demo.targetID, second)
        demo.walk(seconds: 0.5)
        demo.target(first)
        XCTAssertEqual(demo.targetID, second)
        demo.target(UUID())
        XCTAssertEqual(demo.targetID, second)
    }

    func testRevealFiresOnceAtFiftyMetres() {
        var demo = OnboardingV3Demo()
        demo.targetNearest()
        var reveals = 0
        for _ in 0..<200 where demo.walk(seconds: 1.0 / 15) { reveals += 1 }
        XCTAssertEqual(reveals, 1)
        XCTAssertTrue(demo.isRevealed)
        XCTAssertEqual(demo.remaining, OnboardingV3Demo.revealRadius)
        XCTAssertEqual(demo.walkProgress, 1, accuracy: 0.001)
        // Just outside the radius it is still a mystery.
        var near = OnboardingV3Demo()
        near.targetNearest()
        near.walk(seconds: (500 - 51) / OnboardingV3Demo.walkSpeed)
        XCTAssertFalse(near.isRevealed)
    }

    func testCollectOnlyAfterTheReveal() {
        var demo = OnboardingV3Demo()
        demo.targetNearest()
        XCTAssertFalse(demo.collect())
        demo.walk(seconds: 10)
        XCTAssertTrue(demo.collect())
        XCTAssertTrue(demo.isCollected)
        XCTAssertFalse(demo.collect(), "collected once")
    }

    func testSongSelectionIsKeptAndReplaceable() {
        var demo = OnboardingV3Demo()
        XCTAssertNil(demo.chosenTrack)
        let first = demo.seeds[0].track, second = demo.seeds[1].track
        demo.choose(first)
        XCTAssertEqual(demo.chosenTrack, first)
        demo.choose(second)
        XCTAssertEqual(demo.chosenTrack, second)
        demo.choose(nil)
        XCTAssertNil(demo.chosenTrack, "Choose later leaves the seed empty")
    }

    func testDemoSongReplacesTheFirstSeedsTrack() {
        var demo = OnboardingV3Demo()
        let song = demo.seeds[2].track
        demo.useTrack(song)
        XCTAssertEqual(demo.seeds[0].track, song)
        XCTAssertEqual(demo.seeds.count, 4)
    }

    // MARK: - Honest geometry (the walk ends in reach of its seed only)

    func testWalkEndsWithinRevealRadiusOfTheTargetOnly() {
        for seed in OnboardingV3Demo.fixtureSeeds {
            var demo = OnboardingV3Demo()
            demo.target(seed.id)
            demo.walk(toRemaining: OnboardingV3Demo.revealRadius)
            guard let end = demo.walker() else { return XCTFail("a target gives the walker a place") }
            let here = CLLocation(latitude: end.latitude, longitude: end.longitude)
            for other in demo.seeds {
                let metres = here.distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
                if other.id == seed.id {
                    XCTAssertEqual(metres, 50, accuracy: 0.5, "the walk stops at the reveal radius")
                } else {
                    XCTAssertGreaterThan(metres, 80, "another seed would open too (\(Int(metres)) m)")
                }
            }
            XCTAssertEqual(demo.seedsInReach().map(\.id), [seed.id])
        }
    }

    func testFallbackWalkFollowsQueensQuayAndOpensNothingOnTheWay() {
        let all = OnboardingV3Demo.fixtureSeeds.map(\.coordinate)
        for seed in OnboardingV3Demo.fixtureSeeds {
            let route = OnboardingV3Demo.fallbackRoute(to: seed.coordinate)
            XCTAssertTrue(OnboardingV3Demo.isHonest(route, target: seed.coordinate, seeds: all))
            XCTAssertGreaterThan(OnboardingV3Demo.length(route),
                                 OnboardingV3Demo.walkStart - OnboardingV3Demo.revealRadius,
                                 "long enough for the whole 450 m walk")
            // Every step before the end stays outside every seed's 50 m.
            var demo = OnboardingV3Demo()
            demo.target(seed.id)
            for metres in stride(from: OnboardingV3Demo.walkStart, to: 51, by: -5) {
                demo.walk(toRemaining: metres)
                guard let here = demo.walker() else { return XCTFail("a target gives the walker a place") }
                for other in demo.seeds {
                    XCTAssertGreaterThan(Self.metres(here, other.coordinate), 50.5,
                                         "\(Int(metres)) m out, a seed would already open")
                }
            }
        }
    }

    func testDishonestRoutesAreRefused() {
        var demo = OnboardingV3Demo()
        let target = demo.seeds[0], neighbour = demo.seeds[2]
        // Straight past the neighbour: it would open on the way.
        let past = [neighbour.coordinate, OnboardingV3Demo.end(at: target.coordinate)]
        XCTAssertFalse(demo.useRoute(past, for: target.id))
        // Ending short of the reveal radius.
        let short = [OnboardingV3Demo.sidewalk(opposite: target.coordinate),
                     OnboardingV3Demo.sidewalk(opposite: target.coordinate)]
        XCTAssertFalse(demo.useRoute(short, for: target.id))
        let fine = OnboardingV3Demo.fallbackRoute(to: target.coordinate)
        XCTAssertTrue(demo.useRoute(fine, for: target.id))
    }

    func testSeedsStandFarEnoughApartForTheirDecorations() {
        let seeds = OnboardingV3Demo.fixtureSeeds
        for (index, seed) in seeds.enumerated() {
            for other in seeds[(index + 1)...] {
                XCTAssertGreaterThan(Self.metres(seed.coordinate, other.coordinate), 78)
            }
        }
    }

    func testFallingSeedAndDefaultTargetIsAMiddleSeed() {
        let seeds = OnboardingV3Demo.fixtureSeeds
        let west = seeds.sorted { $0.longitude < $1.longitude }
        let first = try? XCTUnwrap(seeds.first)
        XCTAssertNotEqual(first?.id, west.first?.id, "not the west end")
        XCTAssertNotEqual(first?.id, west.last?.id, "not the east end")
        var demo = OnboardingV3Demo()
        demo.targetNearest()
        XCTAssertEqual(demo.targetID, first?.id)
    }

    private static func metres(_ from: CLLocationCoordinate2D, _ end: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: from.latitude, longitude: from.longitude)
            .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
    }

    // MARK: - Back

    func testRewindUndoesOnlyWhatLaterBeatsDid() {
        var demo = OnboardingV3Demo()
        let song = demo.seeds[1].track
        demo.targetNearest()
        demo.walk(seconds: 10)
        demo.collect()
        demo.choose(song)
        var walk = demo
        walk.rewind(to: .song)
        XCTAssertEqual(walk, demo, "back to the song beat changes nothing behind it")
        walk.rewind(to: .walk)
        XCTAssertTrue(walk.isRevealed, "the walk is shown as it was left: the seed open")
        XCTAssertFalse(walk.isCollected, "and not yet collected, so it is on the map")
        XCTAssertEqual(walk.targetID, demo.targetID)
        XCTAssertEqual(walk.remaining, OnboardingV3Demo.revealRadius)
        var flyIn = walk
        flyIn.rewind(to: .flyIn)
        XCTAssertNil(flyIn.targetID)
        XCTAssertFalse(flyIn.isRevealed)
        XCTAssertEqual(flyIn.remaining, OnboardingV3Demo.walkStart)
        XCTAssertEqual(flyIn.chosenTrack, song, "a choice made later is kept for when they come back")
        // Forward again replays: a new seed can be chosen and walked to.
        flyIn.target(demo.seeds[2].id)
        XCTAssertTrue(flyIn.walk(toRemaining: 0))
        XCTAssertTrue(flyIn.collect())
    }

    // MARK: - Welcome globe

    func testSpinTurnsWestAndAFlickSettlesBackIntoIt() {
        var spin = OnboardingV3Spin(pose: OnboardingV3Shot.globe(at: .now).pose)
        let start = spin.pose.longitude
        spin.advance(1)
        XCTAssertEqual(spin.longitudeSpeed, OnboardingV3Spin.turnSpeed, accuracy: 0.001)
        XCTAssertLessThan(Self.turned(from: start, to: spin.pose.longitude), 0, "it turns westward")

        spin.grab()
        let held = spin.pose
        spin.advance(1)
        XCTAssertEqual(spin.pose, held, "held, it stays under the finger")
        spin.drag(east: 10, south: 5)
        XCTAssertEqual(Self.turned(from: held.longitude, to: spin.pose.longitude), -10, accuracy: 0.001)
        XCTAssertEqual(spin.pose.latitude, held.latitude + 5, accuracy: 0.001)

        spin.release(east: -100, south: 0)
        var speeds = [spin.longitudeSpeed]
        for _ in 0..<300 { spin.advance(1.0 / 60); speeds.append(spin.longitudeSpeed) }
        XCTAssertEqual(speeds.first ?? 0, 100, accuracy: 0.001, "the flick carries on")
        XCTAssertEqual(speeds.last ?? 0, OnboardingV3Spin.turnSpeed, accuracy: 0.5, "and settles into the turn")
        let steps = zip(speeds, speeds.dropFirst()).map { abs($1 - $0) }
        XCTAssertLessThan(steps.max() ?? 0, 2, "with no jump on the way")
    }

    func testSpinKeepsAwayFromThePolesAndWrapsTheAntimeridian() {
        var spin = OnboardingV3Spin(pose: .init(latitude: 70, longitude: -179, distance: 26_000_000,
                                                pitch: 0, heading: 0))
        spin.grab()
        spin.drag(east: 3, south: 30)
        XCTAssertEqual(spin.pose.latitude, OnboardingV3Spin.latitudes.upperBound)
        XCTAssertEqual(spin.pose.longitude, 178, accuracy: 0.001)
        spin.zoom(10)
        XCTAssertEqual(spin.pose.distance, OnboardingV3Spin.distances.lowerBound)
        spin.turns = false
        spin.release(east: 0, south: 0)
        let still = spin.pose
        spin.advance(1)
        XCTAssertEqual(spin.pose, still, "with Reduce Motion it moves only when moved")
    }

    private static func turned(from start: Double, to end: Double) -> Double {
        (end - start + 540).truncatingRemainder(dividingBy: 360) - 180
    }
}
