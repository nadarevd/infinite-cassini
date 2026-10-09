import XCTest
import CoreLocation
@testable import Meadow

/// The owner's auto-plant rules. A wrong answer here plants songs nobody
/// listened to, plants at someone's front door, or litters one street with
/// the same seed, so every rule gets its own check.
final class AutoPlantRuleTests: XCTestCase {

    private typealias Rule = AutoPlantRule
    private let here = PlantingMatchTests.here
    private let now = PlantingMatchTests.now

    private func song(_ storeID: String? = "42", playing: Bool = true,
                      elapsed: TimeInterval = 60, duration: TimeInterval = 214) -> Rule.Listening {
        Rule.Listening(storeID: storeID, title: "Song", artist: "Artist",
                       isPlaying: playing, elapsed: elapsed, duration: duration)
    }

    private func decide(_ listening: Rule.Listening, location: CLLocationCoordinate2D?? = nil,
                        plantings: [Seed] = [], home: Rule.HomeZone?? = nil,
                        handled: Rule.Play? = nil) -> Rule.Decision {
        let surroundings = Rule.Surroundings(location: location ?? here, plantings: plantings,
                                             home: home ?? self.home(northOf: 5_000))
        return Rule.decide(listening, in: surroundings, lastHandled: handled, now: now)
    }

    /// A home zone centred `metres` due north of `here`.
    private func home(northOf metres: CLLocationDistance, radius: CLLocationDistance? = nil) -> Rule.HomeZone {
        var zone = Rule.HomeZone(latitude: here.latitude + metres / 111_320, longitude: here.longitude)
        if let radius { zone.radius = radius }
        return zone
    }

    func testPlantsAHeardStoreSong() {
        check(decide(song()) == .plant(storeID: "42"), "a store song heard for a minute is planted")
    }

    func testThreshold() {
        check(decide(song(elapsed: 29.9)) == .skip(.notYet), "a long song needs 30 seconds")
        check(decide(song(elapsed: 30)) == .plant(storeID: "42"), "30 seconds is enough for a long song")
        check(decide(song(elapsed: 19.9, duration: 40)) == .skip(.notYet), "a short song needs half of it")
        check(decide(song(elapsed: 20, duration: 40)) == .plant(storeID: "42"),
              "half of a 40 second song comes before 30 seconds")
        check(decide(song(elapsed: 30, duration: 30)) == .skip(.tooShort), "30 seconds or shorter is never planted")
        check(decide(song(elapsed: 16, duration: 31)) == .plant(storeID: "42"), "31 seconds is long enough")
        check(decide(song(elapsed: 0, duration: 0)) == .skip(.tooShort), "an unknown length is not planted")
    }

    func testNeedsAStoreSongThatIsPlaying() {
        check(decide(song(nil)) == .skip(.noStoreID), "a library-only song has nothing to plant")
        check(decide(song(playing: false)) == .skip(.notPlaying), "a paused song is not being heard here")
    }

    func testNeedsAPreciseFix() {
        check(decide(song(), location: .some(nil)) == .skip(.noLocation), "no precise fix, no plant")
    }

    func testHomeZone() {
        check(decide(song(), home: home(northOf: 150)) == .skip(.atHome), "inside the default 200 m")
        check(decide(song(), home: home(northOf: 199)) == .skip(.atHome), "just inside the edge")
        check(decide(song(), home: home(northOf: 250)) == .plant(storeID: "42"), "outside the zone plants")
        check(decide(song(), home: home(northOf: 250, radius: 300)) == .skip(.atHome), "a wider zone is honoured")
        check(Rule.HomeZone(latitude: 0, longitude: 0).radius == 200, "the default radius is 200 m")
        check(decide(song(), home: .some(nil)) == .skip(.noHome), "nothing is planted before Home is set")
        check(decide(song(), location: .some(nil), home: .some(nil)) == .skip(.noLocation),
              "no fix is reported before no Home")
        let ownNearby = PlantingMatchTests.seed(trackID: "42", metresAway: 10)
        check(decide(song(), plantings: [ownNearby], home: home(northOf: 0)) == .skip(.atHome),
              "home is checked before anything else about position")
    }

    func testDuplicateWithinDiscoveryRadius() {
        let seed = PlantingMatchTests.seed
        check(decide(song(), plantings: [seed("42", 100, 3600)]) == .skip(.plantedNearby),
              "your own live planting 100 m away blocks it")
        check(decide(song(), plantings: [seed("42", 149, 3600)]) == .skip(.plantedNearby),
              "149 m is still inside 150 m")
        check(decide(song(), plantings: [seed("42", 151, 3600)]) == .plant(storeID: "42"),
              "151 m is far enough")
        check(decide(song(), plantings: [seed("42", 10, -1)]) == .plant(storeID: "42"),
              "an expired planting does not block")
        check(decide(song(), plantings: [seed("7", 0, 3600)]) == .plant(storeID: "42"),
              "another song planted here does not block")
        check(decide(song(), plantings: [seed("42", 900, 3600), seed("42", 20, 3600)]) == .skip(.plantedNearby),
              "the nearest planting is the one compared")
    }

    func testSamePlayIsHandledOnce() {
        let handled = Rule.Play(storeID: "42", elapsed: 40)
        check(decide(song(elapsed: 60), handled: handled) == .skip(.alreadyHandled), "later in the same play")
        check(decide(song(elapsed: 36), handled: handled) == .skip(.alreadyHandled),
              "a small scrub back is the same play")
        check(decide(song(elapsed: 34), handled: handled) == .plant(storeID: "42"), "a bigger scrub back is a new play")
        check(decide(song(elapsed: 10), handled: handled) == .skip(.notYet), "back to the start is a new play")
        check(decide(song("7"), handled: handled) == .plant(storeID: "7"), "another song is not handled")
    }

    func testRemember() {
        let handled = Rule.Play(storeID: "42", elapsed: 40)
        check(Rule.remember(song(elapsed: 31), decision: .plant(storeID: "42"), previous: nil)
              == Rule.Play(storeID: "42", elapsed: 31), "a plant marks the play handled")
        check(Rule.remember(song(elapsed: 90), decision: .skip(.alreadyHandled), previous: handled)
              == Rule.Play(storeID: "42", elapsed: 90), "the same play moves its mark forward")
        check(Rule.remember(song(playing: false, elapsed: 38), decision: .skip(.alreadyHandled), previous: handled)
              == handled, "a scrub back keeps the furthest point heard")
        check(Rule.remember(nil, decision: nil, previous: handled) == handled,
              "nothing playing for a moment forgets nothing")
        check(Rule.remember(song("7"), decision: .skip(.notYet), previous: handled) == nil,
              "another song forgets the play, so this one can plant again later")
        check(Rule.remember(song(elapsed: 3), decision: .skip(.notYet), previous: handled) == nil,
              "the song starting again forgets the play")
        check(Rule.remember(song(), decision: .skip(.notYet), previous: nil) == nil, "nothing to remember")
    }

    func testReplayPlantsAgainElsewhere() {
        var handled = Rule.remember(song(elapsed: 30), decision: .plant(storeID: "42"), previous: nil)
        handled = Rule.remember(song(elapsed: 200), decision: .skip(.alreadyHandled), previous: handled)
        handled = Rule.remember(song(elapsed: 2), decision: .skip(.notYet), previous: handled)
        check(decide(song(elapsed: 45), handled: handled) == .plant(storeID: "42"),
              "the same song played again plants again, somewhere else")
    }

    func testWhenItRuns() {
        func allow(enabled: Bool = true, music: Bool = true, premium: Bool = true, foreground: Bool = true,
                   collecting: Bool = false, _ trigger: Rule.Trigger = .musicOrTimer) -> Bool {
            Rule.Conditions(enabled: enabled, showsAppleMusic: music, isPremium: premium,
                            isForeground: foreground, isCollecting: collecting).allow(trigger)
        }
        check(allow(), "on, premium and in the foreground")
        check(allow(.locationFix), "a fix in the foreground counts too")
        check(!allow(enabled: false), "the setting off")
        check(!allow(music: false), "Apple Music now playing off")
        check(!allow(premium: false), "not premium on the server")
        check(!allow(foreground: false), "the background without a session")
        check(!allow(foreground: false, .locationFix), "a background fix without a session")
        check(!allow(foreground: false, collecting: true), "a background timer even during a session")
        check(allow(foreground: false, collecting: true, .locationFix), "a background fix during a session")
        check(!allow(premium: false, foreground: false, collecting: true, .locationFix),
              "a session does not lift the premium gate")
    }
}

/// The runner: one attempt per play, and the event the Undo toast reads.
@MainActor
final class AutoPlanterTests: XCTestCase {

    private let here = PlantingMatchTests.here
    private let song = AutoPlantRule.Listening(storeID: "42", title: "Song", artist: "Artist",
                                               isPlaying: true, elapsed: 45, duration: 214)
    private var surroundings: AutoPlantRule.Surroundings {
        AutoPlantRule.Surroundings(location: here, plantings: [],
                                   home: .init(latitude: here.latitude + 0.05, longitude: here.longitude))
    }

    func testPlantsOncePerPlayAndAnnouncesIt() async {
        let planter = AutoPlanter()
        let seed = PlantingMatchTests.seed(trackID: "42", metresAway: 0)
        var calls = 0
        let first = await planter.evaluate(song, in: surroundings, inBackground: false) { _ in calls += 1; return seed }
        check(first == .plant(storeID: "42"), "the first look plants")
        check(planter.lastPlanted?.seedID == seed.id, "the event carries the new seed")
        check(planter.lastPlanted?.title == "Song" && planter.lastPlanted?.inBackground == false,
              "and what the toast needs")
        var later = song
        later.elapsed = 60
        let second = await planter.evaluate(later, in: surroundings, inBackground: false) { _ in
            calls += 1
            return seed
        }
        check(second == .skip(.alreadyHandled), "the next look skips the same play")
        check(calls == 1, "one plant per play")
    }

    func testAFailedPlantIsNotRetriedThisPlay() async {
        let planter = AutoPlanter()
        var calls = 0
        await planter.evaluate(song, in: surroundings, inBackground: true) { _ in calls += 1; return nil }
        check(planter.lastPlanted == nil, "no event when the plant failed")
        await planter.evaluate(song, in: surroundings, inBackground: true) { _ in calls += 1; return nil }
        check(calls == 1, "a failure is not retried every tick")
    }

    func testSkipsNeverPlant() async {
        let planter = AutoPlanter()
        var early = song
        early.elapsed = 5
        var called = false
        let decision = await planter.evaluate(early, in: surroundings, inBackground: false) { _ in
            called = true
            return nil
        }
        check(decision == .skip(.notYet) && !called, "a skip does not call the plant")
        let nothing = await planter.evaluate(nil, in: surroundings, inBackground: false) { _ in
            called = true
            return nil
        }
        check(nothing == nil && !called, "nothing playing decides nothing")
    }

    func testTimerTicksUntilStopped() async {
        let planter = AutoPlanter()
        let ticked = expectation(description: "ticked")
        ticked.assertForOverFulfill = false
        planter.startTicking(every: 0.05) { ticked.fulfill() }
        planter.startTicking(every: 0.05) { XCTFail("a second start must not add a second timer") }
        await fulfillment(of: [ticked], timeout: 2)
        planter.stopTicking()
    }

    func testWalkCollectsBackgroundPlants() {
        let planter = AutoPlanter()
        let walkA = Date(timeIntervalSince1970: 1_000)
        func plant(_ title: String) -> AutoPlanter.Planted {
            .init(seedID: UUID(), title: title, artist: "A", inBackground: true)
        }
        let first = plant("One")
        _ = planter.recordBackgroundPlant(first, walk: walkA)
        let walk = planter.recordBackgroundPlant(plant("Two"), walk: walkA)
        check(walk.map(\.title) == ["Two", "One"], "newest first, on the same walk")
        let nextWalk = planter.recordBackgroundPlant(plant("Three"), walk: walkA.addingTimeInterval(60))
        check(nextWalk.map(\.title) == ["Three"],
              "another walk starts over")
        planter.forgetWalkPlant(seedID: first.seedID ?? UUID())
        check(planter.walkPlants.count == 1, "forgetting a plant from an old walk changes nothing here")
    }

    func testBackgroundPlantIsMarked() async {
        let planter = AutoPlanter()
        let seed = PlantingMatchTests.seed(trackID: "42", metresAway: 0)
        await planter.evaluate(song, in: surroundings, inBackground: true) { _ in seed }
        check(planter.lastPlanted?.inBackground == true, "the UI can tell a background plant from a foreground one")
    }
}
