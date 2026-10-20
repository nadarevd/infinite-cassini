import SwiftUI

/// The feed's state: what has been loaded, what is loading, and where to
/// continue from.
///
/// Deliberately its own object rather than fields on `AppModel`. With
/// `@Observable`, a view only rebuilds for the properties it actually reads —
/// so a like landing here does not invalidate the map, and the map moving does
/// not invalidate the feed.
@MainActor
@Observable
final class ActivityFeed: ActivityReacting {
    /// Settable only so the shared reaction path can write into it; nothing
    /// else assigns to it.
    var items: [Activity] = []
    private(set) var isLoadingFirstPage = false
    private(set) var isLoadingMore = false
    private(set) var reachedEnd = false
    private(set) var failure: String?

    /// How close to the bottom to start the next page. Two screens of runway,
    /// so the request is already in flight before anyone can reach the end.
    static let prefetchMargin = 8

    /// A hard ceiling on rows held in memory. A feed nobody closes is a leak
    /// otherwise: at some point the oldest pages have to go, and dropping from
    /// the top is invisible because scrolling back that far re-fetches anyway.
    static let windowLimit = 400

    /// UserDefaults key for "the person chose Everyone in the room menu".
    /// The chosen room itself is `AppModel.homePlace`.
    static let showsEveryoneKey = "meadow.feed.showsEveryone"

    /// Switching scope is a new list, not a filter of this one — each has its
    /// own cursor, and mixing them would corrupt both.
    /// The place scope by default. A brand-new account follows nobody, so
    /// opening on Following means opening on an empty screen — and the scope
    /// that always has something in it is also the one only this app can offer.
    var scope: FeedScope = .place {
        didSet {
            guard scope != oldValue else { return }
            reload()
        }
    }

    /// The room the place scope is showing. Nil is the honest "Everyone" —
    /// the whole stream, labelled as the whole stream.
    var place: Place? {
        didSet {
            guard place != oldValue, scope == .place else { return }
            reload()
        }
    }

    private func reload() {
        items = []
        Task { await refresh() }
    }

    private var cursor: String?
    private var loadTask: Task<Void, Never>?
    unowned let backend: MeadowBackend

    init(backend: MeadowBackend) {
        self.backend = backend
    }

    func refresh() async {
        loadTask?.cancel()
        cursor = nil
        reachedEnd = false
        failure = nil
        isLoadingFirstPage = items.isEmpty
        await load(replacing: true)
        isLoadingFirstPage = false
    }

    /// Called as rows appear. Cheap to call often: it is a no-op unless the row
    /// is near the end and nothing is already in flight.
    func loadMoreIfNeeded(currentItem item: Activity) {
        guard !reachedEnd, !isLoadingMore, loadTask == nil else { return }
        guard let index = items.firstIndex(of: item) else { return }
        guard index >= items.count - Self.prefetchMargin else { return }
        loadTask = Task { await load(replacing: false) }
    }

    private func load(replacing: Bool) async {
        if !replacing { isLoadingMore = true }
        defer {
            isLoadingMore = false
            loadTask = nil
        }
        do {
            // One item per person per day of plantings (052), days in the
            // reader's own time zone so "today" means their today.
            let page = try await backend.plantingDayFeed(scope: scope, place: place,
                                                         after: replacing ? nil : cursor, limit: 20,
                                                         timeZone: .current)
            guard !Task.isCancelled else { return }

            if replacing {
                items = page.items
            } else {
                // Guard against a page overlapping what is already held — a
                // cursor makes this rare, but a duplicate id in a `ForEach` is
                // a crash, not a cosmetic bug.
                let known = Set(items.map(\.id))
                items.append(contentsOf: page.items.filter { !known.contains($0.id) })
                trimWindow()
            }
            cursor = page.nextCursor
            reachedEnd = page.nextCursor == nil
            failure = nil
        } catch is CancellationError {
            // Pulling to refresh mid-page is not a failure.
        } catch {
            failure = error.localizedDescription
        }
    }

    private func trimWindow() {
        guard items.count > Self.windowLimit else { return }
        items.removeFirst(items.count - Self.windowLimit)
    }

    /// A post written, deleted, pinned or replied to anywhere in the app,
    /// folded in without a refetch: seeing your own words appear at once is
    /// most of what makes posting feel like it worked.
    func absorb(_ change: PostChange) {
        PostTimeline.apply(change, to: &items, in: .feed(scope, place: place), reachedEnd: reachedEnd)
    }
}
