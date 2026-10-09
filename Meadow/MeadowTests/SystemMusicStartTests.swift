import XCTest
@testable import Meadow

/// When the Music app counts as starting, which is what hands it the pill.
@MainActor
final class SystemMusicStartTests: XCTestCase {

    func testStartsOnPlayOrOnANewSongWhilePlaying() {
        let playing = track("1", "A", isPlaying: true)
        let paused = track("1", "A", isPlaying: false)
        check(playing.startsPlaying(after: nil), "the first song playing")
        check(playing.startsPlaying(after: paused), "paused to playing")
        check(!playing.startsPlaying(after: playing), "the same song still playing")
        check(track("2", "B", isPlaying: true).startsPlaying(after: playing), "the next song while playing")
        check(track(nil, "Imported", isPlaying: true).startsPlaying(after: track(nil, "Other", isPlaying: true)),
              "a new library-only song, told apart by title")
        check(!track("2", "B", isPlaying: false).startsPlaying(after: playing), "a new song loaded but paused")
    }

    private func track(_ id: String?, _ title: String, isPlaying: Bool) -> SystemMusicNowPlaying.SystemTrack {
        .init(storeID: id, title: title, artist: "Artist", isPlaying: isPlaying, duration: 200)
    }
}
