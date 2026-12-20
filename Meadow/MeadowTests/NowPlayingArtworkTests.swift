import XCTest
@testable import Meadow

/// The Music app song's own cover: which reads count, and that no song is
/// ever shown another song's picture.
final class NowPlayingArtworkTests: XCTestCase {
    private typealias Slot = ItemArtworkSlot<String>

    func testASongIsKeyedLikeItsTrack() {
        XCTAssertEqual(Slot.key(storeID: "1440", persistentID: 7, title: "a", artist: "b"), "1440")
        XCTAssertEqual(Slot.key(storeID: nil, persistentID: 7, title: "a", artist: "b"), "library-7")
        XCTAssertEqual(Slot.key(storeID: "", persistentID: 0, title: "a", artist: "b"), "library-a|b",
                       "a zero id is no id")
        XCTAssertNil(Slot.key(storeID: nil, persistentID: 0, title: "", artist: ""))
    }

    func testAReadLandsOnlyForItsOwnSong() throws {
        var slot = Slot()
        let first = try XCTUnwrap(slot.moveTo("A"))
        XCTAssertTrue(slot.isReading)
        XCTAssertNil(slot.moveTo("A"), "same song, no second read")
        _ = slot.moveTo("B")
        XCTAssertFalse(slot.land(first, "art-A", final: true), "a skip happened")
        XCTAssertNil(slot.picture(for: "A"))
        XCTAssertNil(slot.picture(for: "B"))
    }

    func testAPictureIsNeverHandedToAnotherSong() throws {
        var slot = Slot()
        let read = try XCTUnwrap(slot.moveTo("A"))
        XCTAssertTrue(slot.land(read, "art-A", final: true))
        XCTAssertEqual(slot.picture(for: "A"), "art-A")
        XCTAssertNil(slot.picture(for: "B"), "a track still named for another song")
        XCTAssertNil(slot.handle(for: "B"))
        XCTAssertNotNil(slot.handle(for: "A"))
    }

    func testTheSameSongAgainGetsAFreshHandle() throws {
        var slot = Slot()
        let one = try XCTUnwrap(slot.moveTo("A"))
        _ = slot.land(one, "art-A", final: true)
        let first = slot.handle(for: "A")
        _ = slot.moveTo("B")
        let two = try XCTUnwrap(slot.moveTo("A"))
        _ = slot.land(two, "art-A", final: true)
        XCTAssertNotEqual(slot.handle(for: "A"), first, "no cache may serve the earlier read")
    }

    func testAnEmptyReadKeepsWaitingUntilTheLastTry() throws {
        var slot = Slot()
        let read = try XCTUnwrap(slot.moveTo("A"))
        XCTAssertTrue(slot.land(read, nil, final: false))
        XCTAssertTrue(slot.isReading)
        XCTAssertTrue(slot.land(read, nil, final: true))
        XCTAssertFalse(slot.isReading)
        XCTAssertNil(slot.picture(for: "A"))
    }

    func testClearingDropsThePicture() throws {
        var slot = Slot()
        let read = try XCTUnwrap(slot.moveTo("A"))
        _ = slot.land(read, "art-A", final: true)
        XCTAssertNil(slot.moveTo(nil))
        XCTAssertNil(slot.picture(for: "A"))
        XCTAssertFalse(slot.isReading)
    }

    /// Rapid skipping: N songs, each starting a read, reads finishing in a
    /// shuffled order, interleaved with more skips. After every step the
    /// picture held is the current song's own, or nothing.
    func testReadsResolvingOutOfOrderNeverShowAnotherSongsCover() {
        var generator = SeededGenerator(seed: 1_240)
        for _ in 0..<200 {
            var slot = Slot()
            var pending: [Slot.Ticket] = []
            var current: String?
            for step in 0..<40 {
                if Bool.random(using: &generator) || pending.isEmpty {
                    // Skip: sometimes back to a song played earlier.
                    let song = "song-\(Int.random(in: 0..<6, using: &generator))"
                    current = song
                    if let ticket = slot.moveTo(song) { pending.append(ticket) }
                } else {
                    let index = Int.random(in: 0..<pending.count, using: &generator)
                    let ticket = pending.remove(at: index)
                    let empty = Int.random(in: 0..<4, using: &generator) == 0
                    _ = slot.land(ticket, empty ? nil : "art-\(ticket.key)", final: true)
                }
                for song in (0..<6).map({ "song-\($0)" }) where song != current {
                    XCTAssertNil(slot.picture(for: song), "step \(step): \(song) is not playing")
                    XCTAssertNil(slot.handle(for: song))
                }
                if let picture = slot.picture(for: current) {
                    XCTAssertEqual(picture, "art-\(current ?? "")", "step \(step)")
                }
            }
        }
    }

    func testAHandleResolvesOnlyWhileItsReadIsHeld() throws {
        let images = ItemArtworkImages()
        let image = UIImage()
        let url = try XCTUnwrap(ItemArtworkImages.url(key: "1440", generation: 3))
        XCTAssertTrue(ItemArtworkImages.isHandle(url))
        XCTAssertEqual(ItemArtworkImages.parse(url)?.key, "1440")
        images.set("1440", generation: 3, image: image)
        XCTAssertIdentical(images.image(for: url), image)
        images.set("1440", generation: 4, image: image)
        XCTAssertNil(images.image(for: url), "an earlier read of the same song")
        images.set("99", generation: 3, image: image)
        XCTAssertNil(images.image(for: url), "another song")
    }

    func testAnEmptyReadIsRetriedTwiceThenLeft() {
        XCTAssertEqual(ItemArtworkResult.retryDelay(afterAttempt: 0), .seconds(1))
        XCTAssertEqual(ItemArtworkResult.retryDelay(afterAttempt: 1), .seconds(3))
        XCTAssertNil(ItemArtworkResult.retryDelay(afterAttempt: 2))
    }
}

/// Deterministic, so a failure replays.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE5_E9B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
