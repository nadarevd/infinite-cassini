import SwiftUI

/// Which list of people a post's page opens.
enum PostReaction: String, Hashable, Sendable {
    case likes, reposts

    var title: String {
        switch self {
        case .likes: "Liked by"
        case .reposts: "Reposted by"
        }
    }
}

/// One person in such a list, and when they did it (the paging cursor).
struct PostReactor: Hashable, Sendable {
    var actor: ActivityActor
    var at: Date
}

/// Everyone who liked, or reposted, one post: newest first, fifty at a time,
/// more as the list is scrolled.
struct PostReactorsView: View {
    var postID: UUID
    var kind: PostReaction

    @Environment(AppModel.self) private var model
    @State private var people: [PostReactor] = []
    @State private var isLoading = true
    @State private var failed = false
    @State private var reachedEnd = false
    @State private var openProfile: UUID?

    private static let pageSize = 50

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(people, id: \.actor.id) { person in
                    PersonSearchRow(person: person.actor) { openProfile = person.actor.id }
                        .onAppear {
                            if person == people.last { Task { await load() } }
                        }
                    Divider().padding(.leading, 66)
                }
                if isLoading {
                    ProgressView().padding(.vertical, 24)
                } else if failed {
                    Button {
                        Task { await load() }
                    } label: {
                        Label("Couldn't load. Tap to retry.", systemImage: "arrow.clockwise")
                            .font(.footnote)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 24)
                } else if people.isEmpty {
                    Text(kind == .likes ? "No likes yet." : "No reposts yet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 24)
                }
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openProfile) { PublicProfileView(userID: $0) }
        .task { if people.isEmpty { await load() } }
    }

    private func load() async {
        guard !reachedEnd, !(isLoading && !people.isEmpty) else { return }
        isLoading = true
        failed = false
        defer { isLoading = false }
        do {
            let page = try await model.backend.reactors(of: postID, kind: kind,
                                                        before: people.last?.at, limit: Self.pageSize)
            let known = Set(people.map(\.actor.id))
            people.append(contentsOf: page.filter { !known.contains($0.actor.id) })
            if page.count < Self.pageSize { reachedEnd = true }
        } catch is CancellationError {
        } catch {
            failed = true
        }
    }
}
