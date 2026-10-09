import XCTest
import MusicKit
@testable import Meadow

/// The preview catalogue asks Meadow's server for Apple Music results first,
/// and searches iTunes whenever the server has no answer: no key yet, signed
/// out, Apple busy, or nothing found.
@MainActor
final class CatalogServerFallbackTests: XCTestCase {

    func testServerFirstFallsBackOnAnyMissingAnswer() async throws {
        let itunes = [song("9")]
        let fallback: () async throws -> [MusicTrack] = { itunes }

        let demo = try await first(nil, 20, fallback)
        let failing = try await first({ throw AuthError.notSignedIn }, 20, fallback)
        let empty = try await first({ [] }, 20, fallback)
        check(demo == itunes, "no server (demo world, onboarding) searches iTunes")
        check(failing == itunes, "a failing server (503 before the key exists, 401, 502) searches iTunes")
        check(empty == itunes, "an empty answer searches iTunes")

        let server = (1...25).map { song("\($0)") }
        let found = try await first({ server }, 20, { XCTFail("iTunes asked despite an answer"); return [] })
        check(found == Array(server.prefix(20)), "the server's answer is used, cut to the limit")
    }

    /// A hanging server costs one short deadline, then is skipped: the next
    /// search goes straight to iTunes without asking it.
    func testHangingServerTimesOutThenIsSkipped() async throws {
        let pause = ServerSearchPause()
        let asked = Asked()
        let hanging: @Sendable () async throws -> [MusicTrack] = {
            await asked.record("hang", "")
            try await Task.sleep(for: .seconds(30))
            return []
        }
        let started = ContinuousClock.now
        let firstAnswer = try await ITunesCatalog.serverFirst(hanging, limit: 20, deadline: .milliseconds(100),
                                                              pause: pause) { [song("9")] }
        check(ContinuousClock.now - started < .seconds(5), "the deadline is total, not the server's 30 s")
        check(firstAnswer == [song("9")], "iTunes answers after the deadline")
        _ = try await ITunesCatalog.serverFirst(hanging, limit: 20, pause: pause) { [] }
        let calls = await asked.calls.count
        check(calls == 1, "the paused server is not asked again")
    }

    func testPauseDecision() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let pause = ServerSearchPause.pause
        let later = now.addingTimeInterval(ServerSearchPause.length)
        check(pause(ServerSearchPause.TimedOut(), now) == later, "our deadline pauses the server")
        check(pause(URLError(.timedOut), now) == later, "a network timeout pauses it")
        check(pause(AuthError.http(status: 503, code: nil, detail: ""), now) == later, "a 5xx pauses it")
        check(pause(AuthError.http(status: 401, code: nil, detail: ""), now) == nil, "a refused session does not")
        check(pause(AuthError.notSignedIn, now) == nil, "signed out does not")
        check(pause(URLError(.notConnectedToInternet), now) == nil, "offline does not: iTunes is offline too")
        check(!ServerSearchPause.allows(until: later, now: now), "paused until then")
        check(ServerSearchPause.allows(until: later, now: later), "asks again once the pause ends")
        check(ServerSearchPause.allows(until: nil, now: now), "never paused, always asks")
    }

    func testEmptyStateNamesTheCatalogThatWillAnswer() {
        let kind = AppleMusicCatalog.answeringKind
        check(kind(.authorized, .previewCatalog) == .appleMusic, "allowed: Apple Music answers")
        check(kind(.notDetermined, .previewCatalog) == .appleMusic, "not asked yet: the first search asks")
        check(kind(.denied, .previewCatalog) == .previewCatalog, "refused: the preview catalogue answers")
        check(kind(.restricted, .previewCatalog) == .previewCatalog, "restricted: the preview catalogue answers")
        check(ITunesCatalog().answeringKind == .previewCatalog, "other catalogues answer as themselves")
    }

    /// The real search, with a stub server: the term arrives trimmed with a
    /// lowercase storefront, a blank query never reaches the server, and an
    /// answer means no iTunes request at all (so this test needs no network).
    func testSearchSendsTheTrimmedTermToTheServer() async throws {
        let asked = Asked()
        let catalog = ITunesCatalog(serverSearch: { term, storefront in
            await asked.record(term, storefront)
            return (1...5).map { MusicTrack(provider: .previewCatalog, providerTrackID: "\($0)",
                                            title: "Song \($0)", artistName: "Artist") }
        })
        let blank = try await catalog.search("   ")
        let found = try await catalog.search("  clair de lune \n", limit: 3)
        let calls = await asked.calls
        check(blank.isEmpty, "a blank query finds nothing")
        check(found.map(\.providerTrackID) == ["1", "2", "3"], "the server's answer, cut to the limit")
        check(calls.map(\.term) == ["clair de lune"], "only the real query reaches the server, trimmed")
        check(calls.first.map { $0.storefront == $0.storefront.lowercased() } == true, "a lowercase storefront")
    }

    private actor Asked {
        var calls: [(term: String, storefront: String)] = []
        func record(_ term: String, _ storefront: String) { calls.append((term, storefront)) }
    }

    func testDemoWorldCatalogHasNoServerSearch() {
        let catalog = MusicCatalogFactory.catalog(for: .previewCatalog) as? ITunesCatalog
        check(catalog != nil && catalog?.serverSearch == nil, "without auth the catalogue is plain iTunes")
    }

    /// The exact JSON `GET /music/search` answers (sheepjet music-search.js),
    /// nulls included, so a change on either side breaks here first.
    func testServerJSONDecodesAsMusicTrack() throws {
        let json = Data("""
        {"provider":"previewCatalog","providerTrackID":"1440857781","title":"Clair de Lune",
         "artistName":"Claude Debussy","albumName":null,
         "artworkURL":"https://is1-ssl.mzstatic.com/image/thumb/x/300x300bb.jpg",
         "previewURL":"https://audio-ssl.itunes.apple.com/preview.m4a","genre":"Classical",
         "durationMillis":300000,"externalURL":null}
        """.utf8)
        let track = try JSONDecoder().decode(MusicTrack.self, from: json)
        check(track.id == "previewCatalog:1440857781", "same id as the iTunes search, so seeds match")
        check(track.storable?.previewURL == track.previewURL, "the preview passes the app's URL guard")
        check(track.albumName == nil && track.externalURL == nil, "nulls decode as absent")
    }

    /// `serverFirst` with its own pause, so no test pauses the shared one.
    private func first(_ server: (@Sendable () async throws -> [MusicTrack])?, _ limit: Int,
                       _ fallback: () async throws -> [MusicTrack]) async throws -> [MusicTrack] {
        try await ITunesCatalog.serverFirst(server, limit: limit, pause: ServerSearchPause(), fallback: fallback)
    }

    private func song(_ id: String) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: id, title: "Song \(id)", artistName: "Artist")
    }
}
