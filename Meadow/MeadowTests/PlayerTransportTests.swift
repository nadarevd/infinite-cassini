import XCTest
@testable import Meadow

/// The Music app remote's pure parts: back's rule, a skip's direction, what
/// fits in the pill, and which cover may show as songs change.
final class PlayerTransportTests: XCTestCase {

    // MARK: - Back

    func testBackRestartsASongPastThreeSeconds() {
        XCTAssertEqual(SkipBack(elapsed: 3.5), .restart)
        XCTAssertEqual(SkipBack(elapsed: 120), .restart)
    }

    func testBackGoesToThePreviousSongNearTheStart() {
        XCTAssertEqual(SkipBack(elapsed: 0), .previous)
        XCTAssertEqual(SkipBack(elapsed: 3), .previous, "three seconds exactly is still the start")
        XCTAssertEqual(SkipBack(elapsed: .nan), .previous, "an unreadable position is not a reason to restart")
    }

    // MARK: - Direction

    func testASkipGivesTheNextSongChangeItsDirection() {
        var pending = PendingSkip()
        let now = Date()
        pending.record(.forward, now: now)
        XCTAssertEqual(pending.consume(now: now.addingTimeInterval(1)), .forward)
        XCTAssertNil(pending.consume(now: now.addingTimeInterval(1)), "used up by the first change")
    }

    func testAnOldSkipIsNotMistakenForALaterChange() {
        var pending = PendingSkip()
        let now = Date()
        pending.record(.backward, now: now)
        XCTAssertNil(pending.consume(now: now.addingTimeInterval(PendingSkip.lifetime + 1)))
    }

    func testRestartingOnlyForgetsItsOwnSkip() {
        var pending = PendingSkip()
        pending.record(.backward)
        pending.record(.forward)
        pending.cancel(.backward)
        XCTAssertEqual(pending.consume(), .forward, "a next pressed since is kept")

        pending.record(.backward)
        pending.cancel(.backward)
        XCTAssertNil(pending.consume())
    }

    func testSlideFollowsTheDirectionUnlessMotionIsReduced() {
        XCTAssertEqual(ArtworkSlide(direction: .forward, reduceMotion: false, hadPrevious: true), .fromTrailing)
        XCTAssertEqual(ArtworkSlide(direction: .backward, reduceMotion: false, hadPrevious: true), .fromLeading)
        XCTAssertEqual(ArtworkSlide(direction: nil, reduceMotion: false, hadPrevious: true), .crossfade)
        XCTAssertEqual(ArtworkSlide(direction: .forward, reduceMotion: true, hadPrevious: true), .crossfade)
        XCTAssertEqual(ArtworkSlide(direction: .forward, reduceMotion: false, hadPrevious: false), .crossfade,
                       "the first cover has nothing to push out")
    }

    func testSlideStartsBesideAndEndsCentred() {
        let slide = ArtworkSlide.fromTrailing
        XCTAssertEqual(slide.incomingOffset(size: 60, travel: 1), 60)
        XCTAssertEqual(slide.incomingOffset(size: 60, travel: 0), 0)
        XCTAssertEqual(slide.outgoingOffset(size: 60, travel: 1), 0)
        XCTAssertEqual(slide.outgoingOffset(size: 60, travel: 0), -60)
    }

    // MARK: - Pill

    func testAWidePillFitsAllThreeControls() {
        XCTAssertEqual(PillTransport.controls(width: 362, hasPlant: false), [.back, .playPause, .next])
        XCTAssertEqual(PillTransport.controls(width: 362, hasPlant: true), [.back, .playPause, .next])
    }

    func testANarrowPillDropsBackFirstThenNext() {
        XCTAssertEqual(PillTransport.controls(width: 335, hasPlant: true), [.playPause, .next])
        XCTAssertEqual(PillTransport.controls(width: 260, hasPlant: true), [.playPause])
        XCTAssertEqual(PillTransport.controls(width: 0, hasPlant: false), [.playPause], "before the first layout")
    }

    func testTheTitleAlwaysKeepsItsRoomWhenControlsAreShown() {
        for width in stride(from: CGFloat(200), through: 440, by: 1) {
            for plant in [false, true] {
                let controls = PillTransport.controls(width: width, hasPlant: plant)
                guard controls.count > 1 else { continue }
                let used = PillTransport.leading + PillTransport.spacing * 2
                    + (plant ? PillTransport.target + PillTransport.spacing : 0)
                    + CGFloat(controls.count) * PillTransport.target
                XCTAssertGreaterThanOrEqual(width - used, PillTransport.minimumTitle, "\(width) \(plant)")
            }
        }
    }

    func testScrubPositionIsClampedToTheSong() {
        XCTAssertEqual(PlayerClock.position(x: 50, width: 100, duration: 200), 100)
        XCTAssertEqual(PlayerClock.position(x: -10, width: 100, duration: 200), 0)
        XCTAssertEqual(PlayerClock.position(x: 140, width: 100, duration: 200), 200)
        XCTAssertEqual(PlayerClock.position(x: 50, width: 0, duration: 200), 0)
        XCTAssertEqual(PlayerClock.text(187.9), "3:07")
    }

    // MARK: - Covers

    private let a = ArtworkSwap.Request(key: "a", url: URL(string: "https://example.com/a.jpg"))
    private let b = ArtworkSwap.Request(key: "b", url: URL(string: "https://example.com/b.jpg"))
    private let c = ArtworkSwap.Request(key: "c", url: URL(string: "https://example.com/c.jpg"))

    private func bare(_ request: ArtworkSwap.Request) -> ArtworkSwap.Request {
        .init(key: request.key, url: nil)
    }

    func testTheFirstSongShowsThePlaceholderUntilItsCoverLoads() {
        var swap = ArtworkSwap()
        XCTAssertTrue(swap.showsPlaceholder(pending: true))
        XCTAssertEqual(swap.want(a), a.url)
        XCTAssertTrue(swap.loaded(a))
        XCTAssertFalse(swap.showsPlaceholder(pending: false))
    }

    func testTheLastCoverStaysWhileTheNextIsLookedUp() {
        var swap = ArtworkSwap(showing: a)
        XCTAssertNil(swap.want(bare(b)), "no URL yet, nothing to load")
        XCTAssertFalse(swap.showsPlaceholder(pending: true), "a's cover holds while b's is on its way")
        XCTAssertEqual(swap.want(b), b.url)
        XCTAssertTrue(swap.loaded(b))
        XCTAssertEqual(swap.shown, b)
    }

    func testASongWithNoCoverGetsThePlaceholderOnceTheLookupEnds() {
        var swap = ArtworkSwap(showing: a)
        _ = swap.want(bare(b))
        XCTAssertTrue(swap.showsPlaceholder(pending: false), "a's cover would be the wrong song's")
    }

    func testALateCoverForAnOlderSongNeverReplacesTheNewer() {
        var swap = ArtworkSwap(showing: a)
        _ = swap.want(b)
        _ = swap.want(c)
        XCTAssertFalse(swap.loaded(b), "b finished after c started")
        XCTAssertEqual(swap.shown, a)
        XCTAssertTrue(swap.loaded(c))
        XCTAssertFalse(swap.loaded(b), "and still not once c is up")
        XCTAssertEqual(swap.shown, c)
    }

    func testAFailedOldLoadLeavesTheNewerAlone() {
        var swap = ArtworkSwap(showing: a)
        _ = swap.want(b)
        _ = swap.want(c)
        swap.failed(b)
        XCTAssertEqual(swap.shown, a)
        swap.failed(c)
        XCTAssertNil(swap.shown, "the newest failed: placeholder, not a's cover")
        XCTAssertTrue(swap.showsPlaceholder(pending: false))
    }

    func testACoverComesBackAfterAPlaceholderSong() {
        var swap = ArtworkSwap(showing: a)
        _ = swap.want(bare(b))
        XCTAssertTrue(swap.showsPlaceholder(pending: false), "library-only b has no cover")
        swap.placeholderShown()
        XCTAssertEqual(swap.want(a), a.url, "a's cover left the screen, so it loads again")
        XCTAssertTrue(swap.loaded(a))
        XCTAssertFalse(swap.showsPlaceholder(pending: false))
    }

    // MARK: - Seek

    func testPollsBeforeASeekLandsAreIgnored() {
        var hold = SeekHold()
        let now = Date()
        hold.hold(at: 120, now: now)
        XCTAssertFalse(hold.accepts(30, now: now.addingTimeInterval(0.3)), "the old position, polled late")
        XCTAssertTrue(hold.accepts(120.6, now: now.addingTimeInterval(0.6)), "landed")
        XCTAssertTrue(hold.accepts(30, now: now.addingTimeInterval(0.7)), "the hold ended with it")
    }

    func testAHeldSeekGivesUpAfterASecond() {
        var hold = SeekHold()
        let now = Date()
        hold.hold(at: 0, now: now)
        XCTAssertFalse(hold.accepts(95, now: now.addingTimeInterval(0.5)))
        XCTAssertTrue(hold.accepts(95, now: now.addingTimeInterval(1.2)))
        var empty = SeekHold()
        XCTAssertTrue(empty.accepts(42), "no seek, nothing held")
    }

    func testOnlyASidewaysDragScrubs() {
        XCTAssertTrue(PlayerClock.isScrub(CGSize(width: 30, height: 5)))
        XCTAssertTrue(PlayerClock.isScrub(CGSize(width: -30, height: 10)))
        XCTAssertFalse(PlayerClock.isScrub(CGSize(width: 5, height: -40)), "a drag up moves the card")
        XCTAssertFalse(PlayerClock.isScrub(CGSize(width: 0, height: 0)))
    }

    func testTheSameAlbumCoverIsNotReloaded() {
        var swap = ArtworkSwap(showing: a)
        let sameAlbum = ArtworkSwap.Request(key: "a2", url: a.url)
        XCTAssertNil(swap.want(sameAlbum))
        XCTAssertEqual(swap.shown, sameAlbum)
        XCTAssertFalse(swap.showsPlaceholder(pending: false))
    }
}
