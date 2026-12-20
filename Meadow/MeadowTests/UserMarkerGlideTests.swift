import XCTest
import CoreLocation
@testable import Meadow

/// The blue dot's glide between fixes, and the Locate button's flight.
@MainActor
final class UserMarkerGlideTests: XCTestCase {

    private let start = CLLocationCoordinate2D(latitude: 43.65, longitude: -79.38)
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

    func testFirstFixSnaps() {
        var glide = UserMarkerGlide()
        check(glide.position(at: t0) == nil, "no dot before the first fix")
        check(glide.fix(start, at: t0, reduceMotion: false) == .snap, "the first fix snaps")
        check(glide.position(at: t0) == start, "and the dot is on it")
    }

    func testGlideLastsTheGapBetweenFixes() {
        var glide = UserMarkerGlide()
        _ = glide.fix(start, at: t0, reduceMotion: false)
        let next = MockFixtures.offset(start, east: 10, north: 0)
        check(glide.fix(next, at: t0 + 1, reduceMotion: false) == .glide(1), "a fix a second later glides for a second")

        let halfway = glide.position(at: t0 + 1.5)!
        check(abs(UserMarkerGlide.metres(from: start, to: halfway) - 5) < 0.2, "halfway through, the dot is halfway")
        check(glide.position(at: t0 + 5) == next, "after the glide the dot rests on the fix")
        check(glide.position(at: t0 + 0.5) == start, "before the glide starts the dot is where it was")
    }

    func testGlideDurationIsBounded() {
        var glide = UserMarkerGlide()
        _ = glide.fix(start, at: t0, reduceMotion: false)
        let a = MockFixtures.offset(start, east: 5, north: 0)
        check(glide.fix(a, at: t0 + 0.1, reduceMotion: false) == .glide(0.3), "fast fixes still glide 0.3 s")
        let b = MockFixtures.offset(start, east: 10, north: 0)
        check(glide.fix(b, at: t0 + 30, reduceMotion: false) == .glide(4), "a slow fix glides at most 4 s")
    }

    func testRetargetStartsFromTheDrawnPosition() {
        var glide = UserMarkerGlide()
        _ = glide.fix(start, at: t0, reduceMotion: false)
        let east = MockFixtures.offset(start, east: 20, north: 0)
        _ = glide.fix(east, at: t0 + 2, reduceMotion: false)
        // Halfway along, a new fix arrives: the next glide starts there,
        // not back at `start` and not at `east`.
        let north = MockFixtures.offset(east, east: 0, north: 20)
        _ = glide.fix(north, at: t0 + 3, reduceMotion: false)
        let from = glide.from!
        check(abs(UserMarkerGlide.metres(from: start, to: from) - 10) < 0.3, "a glide cut short continues from the dot")
    }

    func testBigJumpAndReduceMotionSnap() {
        var glide = UserMarkerGlide()
        _ = glide.fix(start, at: t0, reduceMotion: false)
        let far = MockFixtures.offset(start, east: 400, north: 0)
        check(glide.fix(far, at: t0 + 1, reduceMotion: false) == .snap, "a jump over 150 m snaps")
        check(glide.position(at: t0 + 1) == far, "straight to the new place")

        let step = MockFixtures.offset(far, east: 5, north: 0)
        check(glide.fix(step, at: t0 + 2, reduceMotion: true) == .snap, "Reduce Motion snaps every fix")
        check(glide.position(at: t0 + 2) == step, "and draws the fix itself")
    }

    func testPlaceAndReset() {
        var glide = UserMarkerGlide()
        glide.place(start, at: t0)
        let next = MockFixtures.offset(start, east: 8, north: 0)
        check(glide.fix(next, at: t0 + 1, reduceMotion: false) == .glide(1), "after placing, the next fix glides")
        glide.reset()
        check(glide.position(at: t0 + 2) == nil, "losing location clears the dot")
        check(glide.fix(next, at: t0 + 3, reduceMotion: false) == .snap, "and the next fix is a first fix again")
    }

    func testRecenterFlightDuration() {
        check(RecenterFlight.duration(metres: 20) == 0.6, "next door is quick")
        check(abs(RecenterFlight.duration(metres: 1_000) - 0.9) < 1e-9, "a kilometre takes 0.9 s")
        check(RecenterFlight.duration(metres: 5_000_000) == 1.6, "never more than 1.6 s")
        check(RecenterFlight.duration(metres: nil) == 1, "unknown distance: a middling flight")
    }

    func testFlightHoldsFixesUntilItLands() {
        var follow = MapFollow()
        follow.touchMoved(distance: 40)
        follow.touchEnded()
        let id = follow.beginFlight()
        check(follow.isFollowing && follow.isFlying && !follow.followsFix,
              "Locate follows again, but fixes wait for the flight")
        check(!follow.cameraSettled(nearTarget: false), "a settle away from the target is the move the flight cut short")
        check(follow.isFlying, "so the flight carries on")
        check(follow.cameraSettled(nearTarget: true), "settling on the target lands it")
        check(follow.followsFix, "and fixes move the camera again")

        // The first flight's timeout fires during a second flight.
        let second = follow.beginFlight()
        follow.landed(id)
        check(follow.isFlying && !follow.followsFix, "a stale timeout does not end a newer flight")
        follow.landed(second)
        check(follow.followsFix, "the newer flight's own timeout does")
    }

    func testFlightTimeoutOnlyEndsItsOwnFlight() {
        var follow = MapFollow()
        let first = follow.beginFlight()
        let second = follow.beginFlight()
        follow.landed(first)
        check(follow.isFlying, "the first flight's timeout does not end the second")
        follow.landed(second)
        check(!follow.isFlying && follow.followsFix, "its own does")
    }

    func testGesturesDuringFlight() {
        var follow = MapFollow()
        follow.beginFlight()
        follow.touchMoved(distance: MapFollow.panThreshold)
        check(!follow.isFollowing && !follow.isFlying, "a pan cancels the flight and stops following")

        follow.beginFlight()
        follow.touchMoved(distance: 2)
        follow.touchEnded()
        check(follow.isFollowing && follow.isFlying, "a pinch keeps following")
        check(follow.cameraSettled(nearTarget: false), "and the settle after it ends the flight where it stopped")
        check(follow.followsFix, "so following carries on from there")

        follow.beginFlight()
        follow.stop()
        check(!follow.isFlying && !follow.followsFix, "framing a seed ends the flight")
    }
}

/// The dot's on-screen glide and the metres-to-points map behind it.
@MainActor
final class DotGlideTests: XCTestCase {

    func testOffsetShrinksLinearlyToZero() {
        let t0 = Date(timeIntervalSinceReferenceDate: 500)
        let glide = DotGlide(start: CGSize(width: -40, height: 20), startedAt: t0, seconds: 2)
        check(glide.offset(at: t0) == CGSize(width: -40, height: 20), "it starts where the dot was drawn")
        check(glide.offset(at: t0 + 1) == CGSize(width: -20, height: 10), "halfway, half the offset is left")
        check(glide.offset(at: t0 + 3) == .zero, "and it ends on the fix")
        check(DotGlide(start: CGSize(width: 9, height: 9), startedAt: t0, seconds: 0).offset(at: t0) == .zero,
              "a snap has no offset")
    }

    func testPulseRunsFromTheClock() {
        let t = Date(timeIntervalSinceReferenceDate: 0)
        check(abs(UserDotView.pulse(at: t)) < 1e-9, "the pulse starts small")
        check(abs(UserDotView.pulse(at: t + 1.4) - 1) < 1e-9, "is fullest 1.4 s later")
        check(abs(UserDotView.pulse(at: t + 2.8)) < 1e-9, "and small again after 2.8 s")
    }

    func testGroundToScreenMapsMetres() {
        // North up, 2 points a metre: east is right, north is up the screen.
        let map = GroundToScreen(east: CGSize(width: 2, height: 0), north: CGSize(width: 0, height: -2))
        let a = CLLocationCoordinate2D(latitude: 43.65, longitude: -79.38)
        let b = MockFixtures.offset(a, east: 10, north: 5)
        let v = map.points(from: a, to: b)
        check(abs(v.width - 20) < 0.3 && abs(v.height + 10) < 0.3, "10 m east and 5 m north is 20 pt right, 10 pt up")
    }
}
