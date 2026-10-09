import XCTest
@testable import Meadow

/// The preview catalogue asks Meadow's server for Apple Music results first,
/// and searches iTunes whenever the server has no answer: no key yet, signed
/// out, Apple busy, or nothing found.
@MainActor
final class CatalogServerFallbackTests: XCTestCase {

    func testServerFirstFallsBackOnAnyMissingAnswer() async throws {
        let itunes = [song("9")]
        let fallback: () async throws -> [MusicTrack] = { itunes }
        let first = ITunesCatalog.serverFirst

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

    private func song(_ id: String) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: id, title: "Song \(id)", artistName: "Artist")
    }
}
