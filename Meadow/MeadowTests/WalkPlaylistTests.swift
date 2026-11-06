import XCTest
@testable import Meadow

/// "My way home is not 6 km but 12 songs": filling a walk with garden songs.
final class WalkPlaylistTests: XCTestCase {

    private struct SplitMix: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    private func track(_ id: String, seconds: Int?) -> MusicTrack {
        MusicTrack(provider: .appleMusic, providerTrackID: id, title: "Song \(id)", artistName: "Artist",
                   durationMillis: seconds.map { $0 * 1000 })
    }

    private func pick(_ walk: TimeInterval, _ pool: [MusicTrack], seed: UInt64 = 7) -> WalkPlaylist.Pick {
        var generator = SplitMix(state: seed)
        return WalkPlaylist.pick(for: walk, from: pool, using: &generator)
    }

    func testFillsTheWalkWithEqualSongs() {
        let pool = (1...40).map { track("\($0)", seconds: 180) }
        let result = pick(36 * 60, pool)
        XCTAssertEqual(result.tracks.count, 12)
        XCTAssertEqual(result.total, 36 * 60)
        XCTAssertFalse(result.isShort)
    }

    func testMusicEndsCloseToArrival() {
        let pool = (1...60).map { track("\($0)", seconds: 120 + ($0 * 37) % 200) }
        for seed in UInt64(1)...50 {
            let result = pick(45 * 60, pool, seed: seed)
            XCTAssertLessThanOrEqual(abs(result.total - 45 * 60), 90, "seed \(seed)")
        }
    }

    func testSameSeedSamePick() {
        let pool = (1...30).map { track("\($0)", seconds: 200) }
        XCTAssertEqual(pick(1_800, pool, seed: 3), pick(1_800, pool, seed: 3))
    }

    func testSmallGardenUsesEverySongOnceAndSaysShort() {
        let pool = [track("a", seconds: 200), track("b", seconds: 200), track("a", seconds: 200)]
        let result = pick(3_600, pool)
        XCTAssertEqual(Set(result.tracks.map(\.id)).count, 2)
        XCTAssertEqual(result.tracks.count, 2)
        XCTAssertTrue(result.isShort)
    }

    func testShortWalkStillGetsOneSong() {
        let result = pick(60, [track("long", seconds: 400)])
        XCTAssertEqual(result.tracks.count, 1)
    }

    func testEmptyGardenPicksNothing() {
        XCTAssertTrue(pick(600, []).tracks.isEmpty)
    }

    func testUnknownLengthCountsAsAssumed() {
        XCTAssertEqual(WalkPlaylist.length(of: track("x", seconds: nil)), WalkPlaylist.assumedSongLength)
        XCTAssertEqual(WalkPlaylist.length(of: track("y", seconds: 0)), WalkPlaylist.assumedSongLength)
    }

    func testNamesAndMinutes() {
        XCTAssertEqual(WalkPlaylist.playlistName(destination: "Union Station", songs: 12),
                       "Walk to Union Station · 12 songs")
        XCTAssertEqual(WalkPlaylist.playlistName(destination: " ", songs: 1), "My walk · 1 song")
        XCTAssertEqual(WalkPlaylist.minutesText(34 * 60 + 10), "34 min")
        XCTAssertEqual(WalkPlaylist.minutesText(72 * 60), "1 h 12 min")
        XCTAssertEqual(WalkPlaylist.minutesText(120 * 60), "2 h")
    }
}
