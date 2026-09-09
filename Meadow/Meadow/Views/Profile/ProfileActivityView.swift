import SwiftUI

/// One lane of one person's activity.
///
/// A store rather than plain `@State` so the lane gets the same optimistic
/// reaction path the feed uses: liking something from your Reposts tab is the
/// same operation, with the same rollback, as liking it in the feed.
@MainActor
@Observable
final class ProfileActivityStore: ActivityReacting {
    var items: [Activity] = []
    private(set) var isLoading = true

    unowned let backend: MeadowBackend

    init(backend: MeadowBackend) {
        self.backend = backend
    }

    func load(userID: UUID, lane: ActivityLane) async {
        isLoading = true
        // `defer`, because a cancelled load must still clear the flag — the
        // view shows a spinner whenever `isLoading` is true, and a lane that
        // never finishes is a lane that spins forever.
        defer { isLoading = false }
        guard let fetched = try? await backend.activity(by: userID, lane: lane, limit: 100) else {
            // Cancelled or failed: keep whatever is already on screen rather
            // than blanking a lane the person is looking at.
            return
        }
        items = fetched
    }
}

/// What somebody has actually done, under their profile.
///
/// Four lanes rather than one list, because they answer different questions:
/// what they said, what they replied to, what they passed on, and what they
/// liked.
///
/// Each lane is its own query. Filtering one page of nearby activity was the
/// obvious shortcut and the wrong one: a like on something across town would
/// simply never appear, and the tab would look empty for reasons that had
/// nothing to do with the person.
struct ProfileActivityView: View {
    var userID: UUID
    /// Bumped by the profile's pull-to-refresh. The lanes sit inside somebody
    /// else's scroll view, so they cannot own the gesture themselves.
    var reloadToken: Int = 0

    @Environment(AppModel.self) private var model
    @State private var lane: ActivityLane = .posts

    /// Somebody else's profile hides the Likes lane. See `ActivityLane.visible`.
    private var visibleLanes: [ActivityLane] {
        ActivityLane.visible(isSelf: userID == model.me?.id)
    }
    @State private var store: ProfileActivityStore?
    @State private var openPost: Activity?
    @State private var openProfile: UUID?
    /// Bumped by a reaction from anywhere else in the app. A lane's *contents*
    /// depend on what you have liked or reposted, so unlike the feed it cannot
    /// just patch a row in place — the row may not be in the list yet.
    @State private var externalReactions = 0

    var body: some View {
        VStack(spacing: 0) {
            lanes
            Divider()
            content
        }
        .padding(.top, 16)
        .task(id: LaneRequest(lane: lane, token: reloadToken &+ externalReactions)) {
            let store = store ?? ProfileActivityStore(backend: model.backend)
            if self.store == nil { self.store = store }
            await store.load(userID: userID, lane: lane)
        }
        .navigationDestination(item: $openProfile) { id in
            PublicProfileView(userID: id)
        }
        .navigationDestination(item: $openPost) { activity in
            PostDetailView(activity: activity)
        }
        .onReceive(NotificationCenter.default.publisher(for: .meadowDidReact)) { note in
            guard let store, let change = ActivityReactionChange.from(note) else { return }
            // Its own reaction is already applied; anything else means the lane
            // has to ask again, because membership may have changed under it.
            if change.source == ObjectIdentifier(store) {
                // With one exception: its own *repost* on the posts lane adds
                // or removes a whole entry, since reposting your own post is
                // how you resurface it and puts it on the wall twice. Patching
                // the row in place would leave the second copy missing until
                // the next refresh.
                guard lane == .posts, change.reposted != nil else { return }
            }
            externalReactions &+= 1
        }
    }

    /// What a lane load is keyed on — the lane itself, plus whatever the
    /// profile last pulled to refresh.
    private struct LaneRequest: Hashable {
        var lane: ActivityLane
        var token: Int
    }

    @ViewBuilder
    private var content: some View {
        if let store, !store.isLoading {
            if store.items.isEmpty {
                Text(lane.empty)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 40)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(store.items, id: \.timelineID) { activity in
                        ActivityRow(
                            activity: activity,
                            onLike: { store.toggleLike(activity) },
                            onRepost: { store.toggleRepost(activity) },
                            // A reply opens the thread it answers. See
                            // `Activity.openTarget`.
                            onOpen: { openPost = activity.openTarget },
                            onOpenProfile: { openProfile = activity.actor.id },
                            onHidden: { store.hide(activity) })
                        Divider().padding(.leading, 68)
                    }
                }
            }
        } else {
            ProgressView().padding(.vertical, 40)
        }
    }

    private var lanes: some View {
        HStack(spacing: 0) {
            ForEach(visibleLanes) { item in
                let isCurrent = lane == item
                Button {
                    withAnimation(.snappy(duration: 0.2)) { lane = item }
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: item.symbol)
                            .font(.subheadline.weight(isCurrent ? .bold : .regular))
                            .foregroundStyle(isCurrent ? Color.primary : .secondary)
                        Capsule()
                            .fill(isCurrent ? Meadow.accent : .clear)
                            .frame(height: 3)
                            .frame(maxWidth: 44)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isCurrent ? [.isSelected, .isButton] : .isButton)
            }
        }
        .frame(height: 44)
    }
}


extension ActivityLane {
    var title: String {
        switch self {
        case .posts:   return "Posts"
        case .replies: return "Replies"
        case .reposts: return "Reposts"
        case .likes:   return "Likes"
        }
    }

    var symbol: String {
        switch self {
        case .posts:   return "text.alignleft"
        case .replies: return "bubble.right"
        case .reposts: return "arrow.2.squarepath"
        case .likes:   return "heart"
        }
    }

    var empty: String {
        switch self {
        case .posts:   return "Nothing posted yet."
        case .replies: return "Nothing replied to yet."
        case .reposts: return "Nothing passed on yet."
        case .likes:   return "Nothing liked yet."
        }
    }
}
