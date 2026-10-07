import SwiftUI

/// Keyword search over the feed, and over people.
///
/// Its own screen rather than a filter on the feed: searching is a different
/// intent from browsing, and pushing means backing out returns you to exactly
/// the row you left.
///
/// People are searched on their own, not only through their posts: the post
/// search can only reach somebody who has posted, so a person who had just
/// joined could not be found by name at all.
struct FeedSearchView: View {
    /// Narrows the search to one person's posts, as a profile's search does.
    var author: ActivityActor? = nil

    @Environment(AppModel.self) private var model

    @State private var query = ""
    @State private var results: [Activity] = []
    @State private var people: [ActivityActor] = []
    @State private var isSearching = false
    @State private var hasSearched = false
    /// The last search failed, as opposed to finding nothing.
    @State private var failed = false
    @State private var searchTask: Task<Void, Never>?
    @State private var openPost: Activity?
    @State private var openProfile: UUID?
    /// New results start at the top, rather than wherever the last ones were
    /// scrolled to, which read as the list jumping.
    @State private var scrollPosition = ScrollPosition(edge: .top)

    private static let peopleLimit = 5

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if !people.isEmpty {
                    sectionHeader("People")
                    ForEach(people) { person in
                        PersonSearchRow(person: person) { openProfile = person.id }
                        Divider()
                    }
                    if !results.isEmpty { sectionHeader("Posts") }
                }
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
        .scrollPosition($scrollPosition)
        .scrollDismissesKeyboard(.immediately)
        .overlay { status }
        // Always shown: the default drawer hides itself as the results scroll
        // and comes back on the way up, so the list under it kept shifting.
        .searchable(text: $query,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: author.map { "Search \($0.handleFormatted)'s posts" } ?? "Search posts, songs, people")
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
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

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal)
            .padding(.top, 16)
            .padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }

    private var isEmpty: Bool { results.isEmpty && people.isEmpty }

    @ViewBuilder
    private var status: some View {
        if isSearching, isEmpty {
            ProgressView()
        } else if failed, isEmpty {
            ContentUnavailableView {
                Label("Search didn't go through", systemImage: "wifi.exclamationmark")
            } description: {
                Text("Check your connection and try again.")
            } actions: {
                Button("Try Again") { schedule(query) }
                    .buttonStyle(.bordered)
            }
        } else if isEmpty {
            EmptyStateView(
                symbol: hasSearched ? "magnifyingglass" : "text.magnifyingglass",
                title: hasSearched ? "Nothing for “\(query)”" : "Find something",
                message: hasSearched
                    ? "Try a song, an artist, or someone's name or handle."
                    : "Search what people wrote, the songs they planted, or the people themselves.")
        }
    }

    /// Debounced, so typing a word does not fire a request per keystroke.
    private func schedule(_ value: String) {
        searchTask?.cancel()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            people = []
            isSearching = false
            hasSearched = false
            failed = false
            return
        }
        isSearching = true
        let backend = model.backend
        let author = author
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            // People only on the everyone search; a profile's search is about
            // that one person's posts. A people search that fails is just an
            // absent section, never the error over posts that loaded.
            async let foundPeople: [ActivityActor] = author == nil
                ? ((try? await backend.searchPeople(trimmed, limit: Self.peopleLimit)) ?? [])
                : []
            do {
                let found = try await backend.searchActivity(trimmed, author: author?.id, limit: 50)
                let foundPeople = await foundPeople
                guard !Task.isCancelled else { return }
                results = found
                people = foundPeople
                failed = false
            } catch {
                let foundPeople = await foundPeople
                guard !Task.isCancelled else { return }
                results = []
                people = foundPeople
                failed = foundPeople.isEmpty
            }
            scrollPosition.scrollTo(edge: .top)
            hasSearched = true
            isSearching = false
        }
    }
}
