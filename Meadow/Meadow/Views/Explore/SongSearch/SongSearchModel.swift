import Foundation
import Observation

/// State for the song search sheet: the query, what it found, and the shelves
/// shown before anything is typed.
///
/// Knows nothing about SwiftUI or `AppModel`. It is handed a catalog and a
/// ranking, which is what lets the same search drive any catalog and lets the
/// rules be checked against a stub with no network.
@MainActor
@Observable
final class SongSearchModel {
    /// Shorter queries match half the catalog and are not worth a request.
    static let minimumQueryLength = 2
    static let resultLimit = 25
    static let shelfLimit = 12

    /// The text in the search field. Every change re-plans the search.
    var query = "" {
        didSet { if query != oldValue { scheduleSearch() } }
    }

    private(set) var phase: SongSearchPhase = .idle
    /// The storefront's chart. Empty when the catalog has none.
    private(set) var popular: [MusicTrack] = []
    /// This account's listening history. Empty for catalogs with no account.
    private(set) var recent: [MusicTrack] = []

    let catalogName: String

    private let catalog: MusicCatalog
    private let ranking: SongRanking
    private let debounce: Duration
    private var searchTask: Task<Void, Never>?

    init(catalog: MusicCatalog, ranking: SongRanking, debounce: Duration = .milliseconds(350)) {
        self.catalog = catalog
        self.ranking = ranking
        self.debounce = debounce
        self.catalogName = catalog.answeringKind.catalogName
    }

    /// The query as it will be sent, or nil while it is too short to send.
    var effectiveQuery: String? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= Self.minimumQueryLength ? trimmed : nil
    }

    /// Loads both shelves side by side. Best effort: a shelf that fails is a
    /// shelf that is not there, never an error over a working search field.
    func loadShelves() async {
        async let popular = try? catalog.popularSongs(limit: Self.shelfLimit)
        async let recent = try? catalog.recentlyPlayed(limit: Self.shelfLimit)
        self.popular = await popular ?? []
        self.recent = await recent ?? []
    }

    /// Runs the current query again, without the debounce. For a retry button.
    func retry() {
        guard let term = effectiveQuery else { return }
        searchTask?.cancel()
        searchTask = Task { await run(term) }
    }

    func clear() { query = "" }

    // MARK: - Search

    private func scheduleSearch() {
        searchTask?.cancel()
        guard let term = effectiveQuery else {
            phase = .idle
            return
        }
        // Skeletons straight away, so the sheet answers the keystroke even
        // while the debounce is still waiting to send it.
        phase = .searching
        searchTask = Task { [debounce] in
            try? await Task.sleep(for: debounce)
            guard !Task.isCancelled else { return }
            await run(term)
        }
    }

    private func run(_ term: String) async {
        phase = .searching
        do {
            let found = try await catalog.search(term, limit: Self.resultLimit)
            // A newer keystroke owns the screen now; this answer is stale.
            guard !Task.isCancelled, effectiveQuery == term else { return }
            phase = SongSearchResults(ranking.rank(found)).map(SongSearchPhase.results)
                ?? .noResults(query: term)
        } catch {
            guard !Task.isCancelled, effectiveQuery == term else { return }
            phase = .failed(message: error.localizedDescription)
        }
    }
}
