import SwiftUI

/// The inbox's state: what has been loaded, what is unread, where to continue.
///
/// Its own object rather than fields on `AppModel`, for the reason
/// `ActivityFeed` is: with `@Observable` a view rebuilds only for what it
/// reads, so the unread badge changing must not invalidate the map, and the
/// map moving must not invalidate the inbox.
@MainActor
@Observable
final class NotificationInbox {

    private(set) var items: [MeadowNotification] = []
    private(set) var isLoadingFirstPage = false
    private(set) var isLoadingMore = false
    private(set) var reachedEnd = false
    private(set) var failure: String?

    /// What the badge shows. Held apart from `items` because it counts rows
    /// that have not been paged in yet — an inbox showing twenty of two
    /// hundred still owes you the true number.
    private(set) var unreadCount = 0

    static let pageSize = 30
    /// How close to the bottom to start the next page.
    static let prefetchMargin = 6

    private var cursor: String?
    private var loadTask: Task<Void, Never>?
    unowned let backend: MeadowBackend
    /// What each row is about, resolved in a batch per page.
    let subjects: NotificationSubjects

    init(backend: MeadowBackend) {
        self.backend = backend
        self.subjects = NotificationSubjects(backend: backend)
    }

    // MARK: - Loading

    /// Empties the inbox, for a sign-out.
    func clear() {
        loadTask?.cancel()
        items = []
        subjects.clear()
        unreadCount = 0
        cursor = nil
        reachedEnd = false
        failure = nil
    }

    func refresh() async {
        loadTask?.cancel()
        cursor = nil
        reachedEnd = false
        failure = nil
        isLoadingFirstPage = items.isEmpty
        await load(replacing: true)
    }

    func loadMoreIfNeeded(currentItem item: MeadowNotification) {
        guard !reachedEnd, !isLoadingMore, !isLoadingFirstPage else { return }
        guard let index = items.firstIndex(of: item),
              index >= items.count - Self.prefetchMargin else { return }
        loadTask = Task { await load(replacing: false) }
    }

    private func load(replacing: Bool) async {
        if !replacing { isLoadingMore = true }
        defer {
            isLoadingFirstPage = false
            isLoadingMore = false
        }
        do {
            let page = try await backend.notifications(after: replacing ? nil : cursor,
                                                       limit: Self.pageSize)
            guard !Task.isCancelled else { return }
            items = replacing ? page.items : items + page.items
            cursor = page.nextCursor
            reachedEnd = page.nextCursor == nil
            unreadCount = page.unreadCount
            failure = nil
            await subjects.load(for: page.items)
        } catch is CancellationError {
            // A refresh superseding a load in flight is the feature working.
        } catch let error as URLError where error.code == .cancelled {
        } catch {
            failure = error.localizedDescription
        }
    }

    /// Refreshes just the badge. Cheap enough to call whenever the app comes
    /// forward, which is when a count is most likely to be stale.
    func refreshUnreadCount() async {
        unreadCount = (try? await backend.unreadNotificationCount()) ?? unreadCount
    }

    // MARK: - Reading

    /// Marks what the person is currently looking at as read.
    ///
    /// Optimistic, and deliberately not rolled back if the write fails: the
    /// cost of wrongly showing a row as read is that they saw it and the badge
    /// agrees, while re-marking it unread under someone who just read it is
    /// the more confusing of the two mistakes.
    func markRead(_ notifications: [MeadowNotification]) async {
        let unread = notifications.filter { !$0.isRead }
        guard !unread.isEmpty else { return }

        let ids = Set(unread.map(\.id))
        for index in items.indices where ids.contains(items[index].id) {
            items[index].isRead = true
        }
        unreadCount = max(0, unreadCount - unread.count)
        try? await backend.markNotificationsRead(unread)
    }

    func markAllRead() async {
        for index in items.indices { items[index].isRead = true }
        unreadCount = 0
        try? await backend.markAllNotificationsRead()
    }
}
