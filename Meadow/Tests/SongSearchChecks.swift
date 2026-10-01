import Foundation

/// Standalone checks for the song search sheet's rules: no app bundle,
/// network, or simulator. The catalog is a stub, so every answer is known.
@main
struct SongSearchChecks {
    static func main() async {
        rankingChecks()
        resultsChecks()
        await modelChecks()

        if failures.isEmpty {
            print("All \(passed) song search checks passed.")
        } else {
            print("\(failures.count) of \(passed + failures.count) checks failed:")
            failures.forEach { print("  ✗ \($0)") }
            exit(1)
        }
    }

    // MARK: Ranking

    static func rankingChecks() {
        let pop1 = track("1", genre: "Pop"), rock = track("2", genre: "Rock")
        let none = track("3", genre: nil), pop2 = track("4", genre: "Pop")
        let jazz = track("5", genre: "Jazz")
        let input = [pop1, rock, none, pop2, jazz]

        check(SongRanking(genrePriorities: []).rank(input) == input,
              "no priorities keeps catalog order")
        check(SongRanking(genrePriorities: ["Rock"]).rank(input).map(\.providerTrackID) == ["2", "1", "3", "4", "5"],
              "a preferred genre moves to the front, everything else keeps its order")
        check(SongRanking(genrePriorities: ["Jazz", "Pop"]).rank(input).map(\.providerTrackID) == ["5", "1", "4", "2", "3"],
              "priorities apply in order, and ties keep catalog order")
        check(SongRanking(genrePriorities: ["Metal"]).rank(input) == input,
              "a priority no result has changes nothing")
    }

    // MARK: Results

    static func resultsChecks() {
        check(SongSearchResults([]) == nil, "an empty list is not a result set")
        let split = SongSearchResults([track("1"), track("2"), track("3")])
        check(split?.top.providerTrackID == "1", "the first track is the top result")
        check(split?.others.map(\.providerTrackID) == ["2", "3"], "the rest follow in order")
        check(SongSearchResults([track("1")])?.others.isEmpty == true, "a single match has no others")
    }

    // MARK: Model

    @MainActor
    static func modelChecks() async {
        let catalog = StubCatalog(results: ["city pop": [track("1"), track("2")]],
                                  popular: [track("p1")], recent: [track("r1"), track("r2")])
        let search = SongSearchModel(catalog: catalog, ranking: SongRanking(genrePriorities: []),
                                     debounce: .milliseconds(10))

        check(search.phase == .idle, "starts idle")
        check(search.catalogName == "Preview Catalog", "names the catalog without a qualifier")

        await search.loadShelves()
        check(search.popular.map(\.providerTrackID) == ["p1"], "loads the popular shelf")
        check(search.recent.map(\.providerTrackID) == ["r1", "r2"], "loads the recent shelf")

        search.query = "c"
        check(search.phase == .idle, "a one-letter query stays idle")
        search.query = "  "
        check(search.phase == .idle, "whitespace is not a query")

        search.query = "city pop"
        check(search.phase == .searching, "a real query shows skeletons immediately")
        await settle()
        if case .results(let r) = search.phase {
            check(r.top.providerTrackID == "1" && r.others.count == 1, "results arrive split into top and others")
        } else { check(false, "results arrive split into top and others") }

        search.query = "nothing here"
        await settle()
        check(search.phase == .noResults(query: "nothing here"), "an empty answer says which query found nothing")

        search.clear()
        check(search.phase == .idle && search.query.isEmpty, "clearing returns to the shelves")

        search.query = "fail"
        await settle()
        if case .failed = search.phase { check(true, "a catalog error becomes a failed phase") }
        else { check(false, "a catalog error becomes a failed phase") }

        // Typing past an in-flight query must not let its late answer win.
        let slow = StubCatalog(results: ["slow": [track("s")], "fast": [track("f")]],
                               delays: ["slow": .milliseconds(120)])
        let racing = SongSearchModel(catalog: slow, ranking: SongRanking(genrePriorities: []),
                                     debounce: .milliseconds(1))
        racing.query = "slow"
        try? await Task.sleep(for: .milliseconds(20))
        racing.query = "fast"
        try? await Task.sleep(for: .milliseconds(250))
        if case .results(let r) = racing.phase {
            check(r.top.providerTrackID == "f", "a stale answer never replaces a newer query's results")
        } else { check(false, "a stale answer never replaces a newer query's results") }

        let bare = SongSearchModel(catalog: StubCatalog(results: [:], shelvesThrow: true),
                                   ranking: SongRanking(genrePriorities: []))
        await bare.loadShelves()
        check(bare.popular.isEmpty && bare.recent.isEmpty, "shelves that fail are simply absent")
    }

    static func settle() async { try? await Task.sleep(for: .milliseconds(80)) }

    // MARK: Helpers

    nonisolated(unsafe) static var passed = 0
    nonisolated(unsafe) static var failures: [String] = []

    static func check(_ condition: Bool, _ name: String) {
        if condition { passed += 1 } else { failures.append(name) }
    }

    static func track(_ id: String, genre: String? = nil) -> MusicTrack {
        MusicTrack(provider: .previewCatalog, providerTrackID: id, title: "Song \(id)",
                   artistName: "Artist", albumName: nil, artworkURL: nil, previewURL: nil,
                   genre: genre, durationMillis: nil, externalURL: nil)
    }
}

/// Answers from a table. "fail" throws; shelves can be made to throw.
struct StubCatalog: MusicCatalog {
    var results: [String: [MusicTrack]]
    var popular: [MusicTrack] = []
    var recent: [MusicTrack] = []
    var delays: [String: Duration] = [:]
    var shelvesThrow = false

    var kind: MusicProviderKind { .previewCatalog }

    func search(_ query: String, limit: Int) async throws -> [MusicTrack] {
        if let delay = delays[query] { try? await Task.sleep(for: delay) }
        if query == "fail" { throw MusicCatalogError.badResponse }
        return results[query] ?? []
    }

    func popularSongs(limit: Int) async throws -> [MusicTrack] {
        if shelvesThrow { throw MusicCatalogError.badResponse }
        return popular
    }

    func recentlyPlayed(limit: Int) async throws -> [MusicTrack] {
        if shelvesThrow { throw MusicCatalogError.badResponse }
        return recent
    }
}
