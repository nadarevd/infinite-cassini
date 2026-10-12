import XCTest
@testable import Meadow

/// When the Music app counts as starting, and which starts hand it the pill.
@MainActor
final class SystemMusicStartTests: XCTestCase {

    func testHowTheMusicAppStarted() {
        let playing = track("1", "A", isPlaying: true)
        let paused = track("1", "A", isPlaying: false)
        check(playing.start(after: nil) == .fromStopped, "the first song playing")
        check(playing.start(after: paused) == .fromStopped, "paused to playing")
        check(playing.start(after: playing) == nil, "the same song still playing")
        check(track("2", "B", isPlaying: true).start(after: playing) == .newSong, "the next song while playing")
        check(track("2", "B", isPlaying: true).start(after: paused) == .fromStopped,
              "a new song after a pause is a start, not a skip")
        check(track(nil, "Imported", isPlaying: true).start(after: track(nil, "Other", isPlaying: true)) == .newSong,
              "a new library-only song, told apart by title")
        check(track("2", "B", isPlaying: false).start(after: playing) == nil, "a new song loaded but paused")
        check(track("1", "A", isPlaying: true).start(after: track("1", "", isPlaying: true)) == nil,
              "a title loading late is the same song, not a new one")
    }

    func testWhichStartsShowThePill() {
        check(!AppleMusicInPlayer.off.showsPill(on: .fromStopped), "off never shows it")
        check(!AppleMusicInPlayer.off.showsPill(on: .newSong), "off never shows it")
        check(AppleMusicInPlayer.whenMusicStarts.showsPill(on: .fromStopped), "starting Music shows it")
        check(!AppleMusicInPlayer.whenMusicStarts.showsPill(on: .newSong),
              "a new song does not bring a dismissed pill back")
        check(AppleMusicInPlayer.followEverySong.showsPill(on: .fromStopped), "follow shows it on start")
        check(AppleMusicInPlayer.followEverySong.showsPill(on: .newSong), "and on every new song")
    }

    func testOldSwitchMigrates() throws {
        func decode(_ json: String) throws -> AppModel.Settings {
            try JSONDecoder().decode(AppModel.Settings.self, from: Data(json.utf8))
        }
        let wasOn = try decode(#"{"showsAppleMusic":true}"#).appleMusicInPlayer
        let wasOff = try decode(#"{"showsAppleMusic":false}"#).appleMusicInPlayer
        let fresh = try decode("{}").appleMusicInPlayer
        let both = try decode(#"{"appleMusicInPlayer":"whenMusicStarts","showsAppleMusic":true}"#).appleMusicInPlayer
        check(wasOn == .followEverySong, "on becomes Follow")
        check(wasOff == .off, "off stays Off")
        check(fresh == .off, "a fresh install reads nothing until asked")
        check(both == .whenMusicStarts, "the new key wins over the old one")
        var settings = AppModel.Settings()
        settings.showsAppleMusic = true
        check(settings.appleMusicInPlayer == .followEverySong, "turning it on picks Follow")
        settings.appleMusicInPlayer = .whenMusicStarts
        settings.showsAppleMusic = true
        check(settings.appleMusicInPlayer == .whenMusicStarts, "turning on what is on keeps the choice")
        let saved = try JSONEncoder().encode(settings)
        let reloaded = try JSONDecoder().decode(AppModel.Settings.self, from: saved)
        check(reloaded.appleMusicInPlayer == .whenMusicStarts, "the choice survives a save")
    }

    private func track(_ id: String?, _ title: String, isPlaying: Bool) -> SystemMusicNowPlaying.SystemTrack {
        .init(storeID: id, title: title, artist: "Artist", isPlaying: isPlaying, duration: 200)
    }
}
