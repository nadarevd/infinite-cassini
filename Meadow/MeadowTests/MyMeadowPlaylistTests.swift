import XCTest
@testable import Meadow

/// A library that records what it was asked and answers as told.
private actor FakeLibrary: MusicLibraryWriting {
    var access: MusicLibraryAccess = .available
    var failure: Error?
    var playlistID = "pl-1"
    var known: Set<String> = []
    var unmatched: Set<String> = []
    private(set) var calls: [(ids: [String], playlistID: String?)] = []
    /// Holds the append open until released, to test concurrent taps.
    var gate: CheckedContinuation<Void, Never>?
    var holds = false

    func set(access: MusicLibraryAccess) { self.access = access }
    func set(failure: Error?) { self.failure = failure }
    func set(playlistID: String) { self.playlistID = playlistID }
    func set(unmatched: Set<String>) { self.unmatched = unmatched }
    func hold() { holds = true }
    func release() { gate?.resume(); gate = nil; holds = false }

    func libraryAccess() async -> MusicLibraryAccess { access }

    func append(_ tracks: [MusicTrack], playlistID: String?, name: String) async throws -> PlaylistAppendResult {
        let ids = tracks.map(\.providerTrackID)
        calls.append((ids, playlistID))
        if holds { await withCheckedContinuation { gate = $0 } }
        if let failure { throw failure }
        let matched = Set(ids).subtracting(unmatched)
        let fresh = matched.subtracting(known)
        known.formUnion(fresh)
        return PlaylistAppendResult(playlistID: unmatched.isSuperset(of: ids) ? "" : self.playlistID,
                                    playlistName: name, added: fresh.count,
                                    skipped: ids.count - matched.count)
    }
}

@MainActor
final class MyMeadowPlaylistTests: XCTestCase {
    private var defaults: UserDefaults!
    private var library: FakeLibrary!

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: "MyMeadowPlaylistTests")
        defaults.removePersistentDomain(forName: "MyMeadowPlaylistTests")
        library = FakeLibrary()
    }

    private func track(_ id: String) -> MusicTrack {
        MusicTrack(provider: .appleMusic, providerTrackID: id, title: "Song \(id)", artistName: "Artist")
    }

    private func playlist() async -> MyMeadowPlaylist {
        let playlist = MyMeadowPlaylist(library: library, defaults: defaults)
        await playlist.refreshAccess()
        return playlist
    }

    func testOfferedOnlyForAppleMusicWithLibraryAccess() async {
        let playlist = await playlist()
        check(playlist.isOffered(provider: .appleMusic), "Apple Music with a library is offered")
        check(!playlist.isOffered(provider: .previewCatalog), "the preview catalog never is")

        await library.set(access: .notDetermined)
        await playlist.refreshAccess()
        check(playlist.isOffered(provider: .appleMusic), "not asked yet is offered, the add asks")

        await library.set(access: .unavailable)
        await playlist.refreshAccess()
        check(!playlist.isOffered(provider: .appleMusic), "no subscription is not offered")
        let outcome = await playlist.add(track("1"))
        check(outcome == .unavailable, "an add without access does nothing")
        let calls = await library.calls
        check(calls.isEmpty, "and never reaches the library")
    }

    func testAddCreatesThenReusesThePlaylist() async {
        let playlist = await playlist()
        let first = await playlist.add(track("1"))
        check(first == .added(playlist: "My Meadow"), "the first add lands in My Meadow")
        check(playlist.playlistID == "pl-1", "and remembers the playlist")
        check(playlist.contains(track("1")), "and the song")

        _ = await playlist.add(track("2"))
        let calls = await library.calls
        check(calls.first?.playlistID == nil, "the first add has no playlist to name")
        check(calls.last?.playlistID == "pl-1", "the next reuses it")

        let again = MyMeadowPlaylist(library: library, defaults: defaults)
        check(again.playlistID == "pl-1" && again.contains(track("2")), "both survive a relaunch")
    }

    func testManualAddAsksTheLibraryButAutoAddDoesNot() async {
        let playlist = await playlist()
        _ = await playlist.add(track("1"))
        let manual = await playlist.add(track("1"))
        check(manual == .alreadyThere, "a second tap says it is already there")
        var calls = await library.calls
        check(calls.count == 2, "a tap always asks the library")

        let auto = await playlist.autoAdd(track("1"))
        check(auto == .alreadyThere, "collecting a song twice adds it once")
        calls = await library.calls
        check(calls.count == 2, "without asking the library again")

        let fresh = await playlist.autoAdd(track("3"))
        check(fresh == .added(playlist: "My Meadow"), "a new collect is added")
    }

    func testConcurrentAddsOfTheSameSongAreRefused() async {
        let playlist = await playlist()
        await library.hold()
        let first = Task { await playlist.add(track("1")) }
        while await library.calls.isEmpty { await Task.yield() }
        check(playlist.isAdding(track("1")), "the song shows as adding")
        let second = await playlist.add(track("1"))
        check(second == .busy, "a second tap while the first runs is refused")
        await library.release()
        let outcome = await first.value
        check(outcome == .added(playlist: "My Meadow"), "the first still lands")
        check(!playlist.isAdding(track("1")), "and is no longer adding")
    }

    func testRefusedPermissionHidesTheFeature() async {
        let playlist = await playlist()
        await library.set(failure: MusicCatalogError.notAuthorized("Allow Apple Music"))
        let outcome = await playlist.add(track("1"))
        check(outcome == .failed("Allow Apple Music"), "the refusal is reported")
        check(!playlist.isOffered(provider: .appleMusic), "and the action goes away")
        check(!playlist.contains(track("1")), "nothing is recorded")
    }

    func testOtherFailuresKeepTheFeature() async {
        let playlist = await playlist()
        await library.set(failure: MusicCatalogError.unavailable("Offline"))
        let outcome = await playlist.add(track("1"))
        check(outcome == .failed("Offline"), "the failure is reported")
        check(outcome.message?.isError == true, "as an error toast")
        check(playlist.isOffered(provider: .appleMusic), "and the action stays")
        check(!playlist.contains(track("1")), "nothing is recorded")
    }

    func testUnmatchedSongs() async {
        let playlist = await playlist()
        await library.set(unmatched: ["9"])
        let outcome = await playlist.add(track("9"))
        check(outcome == .notMatched, "a song Apple Music lacks says so")
        check(outcome.message?.isError == true, "as an error")
        check(playlist.playlistID == nil, "and no playlist id is invented")
        let empty = await playlist.append([])
        check(empty == .busy, "an empty append does nothing")
    }

    func testANewPlaylistForgetsTheOldRecord() async {
        let playlist = await playlist()
        _ = await playlist.add(track("1"))
        await library.set(playlistID: "pl-2")
        _ = await playlist.add(track("2"))
        check(playlist.playlistID == "pl-2", "a recreated playlist is adopted")
        check(!playlist.contains(track("1")), "songs from the deleted one are forgotten")
        check(playlist.contains(track("2")), "the new song is kept")
    }

    func testForget() async {
        let playlist = await playlist()
        _ = await playlist.add(track("1"))
        playlist.forget()
        let again = MyMeadowPlaylist(library: library, defaults: defaults)
        check(again.playlistID == nil && !again.contains(track("1")), "signing out clears both")
    }

    func testPendingFinds() async {
        let playlist = await playlist()
        let start = Date(timeIntervalSince1970: 1_757_000_000)
        func found(_ id: String, at offset: TimeInterval?) -> Seed {
            var seed = Seed(id: UUID(), planterID: UUID(), track: track(id), latitude: 0, longitude: 0,
                            createdAt: start, expiresAt: start.addingTimeInterval(9999), isCollectedByMe: true)
            seed.collectedAt = offset.map { start.addingTimeInterval($0) }
            return seed
        }
        let seeds = [found("3", at: 30), found("1", at: 10), found("2", at: 20), found("0", at: nil)]
        let all = playlist.pending(in: seeds, since: nil).map(\.track.providerTrackID)
        check(all == ["1", "2", "3"], "every dated find is pending, oldest first")
        let later = playlist.pending(in: seeds, since: start.addingTimeInterval(15)).map(\.track.providerTrackID)
        check(later == ["2", "3"], "only finds after the last append")
        _ = await playlist.add(track("2"))
        let left = playlist.pending(in: seeds, since: nil).map(\.track.providerTrackID)
        check(left == ["1", "3"], "a song already added is not pending")
    }

    func testMessages() {
        check(MyMeadowPlaylist.Outcome.added(playlist: "My Meadow").message?.text == "Added to “My Meadow”",
              "success names the playlist")
        check(MyMeadowPlaylist.Outcome.alreadyThere.message?.isError == false, "a duplicate is not an error")
        check(MyMeadowPlaylist.Outcome.busy.message == nil, "busy is silent")
        check(MyMeadowPlaylist.Outcome.unavailable.message == nil, "unavailable is silent")
    }

    func testDemoLibrary() async throws {
        let demo = DemoMusicLibrary()
        let access = await demo.libraryAccess()
        check(access == .available, "the demo world always offers it")
        let first = try await demo.append([track("1"), track("1")], playlistID: nil, name: "My Meadow")
        check(first.added == 1 && first.playlistID == "demo-my-meadow", "a repeated song is added once")
        let second = try await demo.append([track("1")], playlistID: "x", name: "My Meadow")
        check(second.added == 0 && second.playlistID == "x", "and not again")
    }
}
