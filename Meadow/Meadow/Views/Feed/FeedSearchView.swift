import SwiftUI

/// Keyword search over the feed.
///
/// Its own screen rather than a filter on the feed: searching is a different
/// intent from browsing, and pushing means backing out returns you to exactly
/// the row you left.
struct FeedSearchView: View {
    /// Narrows the search to one person's posts, as a profile's search does.
    var author: ActivityActor? = nil

    @Environment(AppModel.self) private var model

    @State private var query = ""
    @State private var results: [Activity] = []
    @State private var isSearching = false
    @State private var hasSearched = false
    /// The last search failed, as opposed to finding nothing.
    @State private var failed = false
    @State private var searchTask: Task<Void, Never>?
    @State private var openPost: Activity?
    @State private var openProfile: UUID?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(results) { activity in
                    ActivityRow(
                        activity: activity,
                        onLike: {}, onRepost: {},
                        onOpen: { openPost = activity },
                        onOpenProfile: { openProfile = activity.actor.id })
                    Divider()
                }
            }
        }
        .overlay { status }
        .searchable(text: $query, prompt: author.map { "Search \($0.handleFormatted)'s posts" } ?? "Search posts, songs, people")
        .autocorrectionDisabled()
        .navigationTitle(author?.displayName ?? "Search")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openPost) { PostDetailView(activity: $0) }
        .navigationDestination(item: $openProfile) { PublicProfileView(userID: $0) }
        .onReceive(NotificationCenter.default.publisher(for: .meadowPostDidChange)) { note in
            // A post deleted from its menu here leaves the results at once.
            if let change = PostChange.from(note) { PostTimeline.apply(change, to: &results, in: .search) }
        }
        .onChange(of: query) { _, value in schedule(value) }
        .onDisappear { searchTask?.cancel() }
    }

    @ViewBuilder
    private var status: some View {
        if isSearching, results.isEmpty {
            ProgressView()
        } else if failed, results.isEmpty {
            ContentUnavailableView {
                Label("Search didn't go through", systemImage: "wifi.exclamationmark")
            } description: {
                Text("Check your connection and try again.")
            } actions: {
                Button("Try Again") { schedule(query) }
                    .buttonStyle(.bordered)
            }
        } else if results.isEmpty {
            EmptyStateView(
                symbol: hasSearched ? "magnifyingglass" : "text.magnifyingglass",
                title: hasSearched ? "Nothing for “\(query)”" : "Find something",
                message: hasSearched
                    ? "Try a song, an artist, or someone's handle."
                    : "Search what people wrote, the songs they planted, or who planted them.")
        }
    }

    /// Debounced, so typing a word does not fire a request per keystroke.
    private func schedule(_ value: String) {
        searchTask?.cancel()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            isSearching = false
            hasSearched = false
            failed = false
            return
        }
        isSearching = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            do {
                let found = try await model.backend.searchActivity(trimmed, author: author?.id, limit: 50)
                guard !Task.isCancelled else { return }
                results = found
                failed = false
            } catch {
                guard !Task.isCancelled else { return }
                results = []
                failed = true
            }
            hasSearched = true
            isSearching = false
        }
    }
}
