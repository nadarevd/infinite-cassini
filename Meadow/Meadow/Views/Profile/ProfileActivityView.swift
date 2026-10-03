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
    private(set) var isLoadingMore = false
    /// False once a page comes back short: there is nothing older to ask for.
    private(set) var hasMore = true
    /// The first page failed. Shown as an error, not as an empty lane, so a
    /// dropped connection does not read as your posts being gone.
    private(set) var failed = false

    /// Small, because every lane loads its first page when a profile opens.
    static let pageSize = 20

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
        guard let fetched = try? await backend.activity(by: userID, lane: lane,
                                                         limit: Self.pageSize, before: nil) else {
            // Cancelled or failed: keep whatever is already on screen rather
            // than blanking a lane the person is looking at.
            if !Task.isCancelled { failed = items.isEmpty }
            return
        }
        failed = false
        items = fetched
        hasMore = fetched.count == Self.pageSize
    }

    /// The next page, older than the last row on screen.
    func loadMore(userID: UUID, lane: ActivityLane) async {
        guard hasMore, !isLoading, !isLoadingMore, let last = items.last else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        guard let fetched = try? await backend.activity(by: userID, lane: lane,
                                                         limit: Self.pageSize,
                                                         before: last.pageDate) else { return }
        // A repost and its original can straddle a page boundary.
        let seen = Set(items.map(\.timelineID))
        items += fetched.filter { !seen.contains($0.timelineID) }
        hasMore = fetched.count == Self.pageSize
    }
}

/// What somebody has actually done, under their profile.
///
/// Lanes rather than one list, because they answer different questions:
/// what they said, what they replied to, what they passed on, what they
/// liked, and what they planted.
///
/// Each lane is its own query. Filtering one page of nearby activity was the
/// obvious shortcut and the wrong one: a like on something across town would
/// simply never appear, and the tab would look empty for reasons that had
/// nothing to do with the person.
///
/// The tabs are pages in a horizontal paging scroll view, all loaded side by
/// side. A drag is continuous (half-way shows half of each), and every page
/// keeps its own contents, so settling on a tab never refetches it.
struct ProfileActivityView: View {
    var userID: UUID
    /// Bumped by the profile's pull-to-refresh. The lanes sit inside somebody
    /// else's scroll view, so they cannot own the gesture themselves.
    var reloadToken: Int = 0
    /// How far below the top of the profile's scroll view the tab bar pins:
    /// the status bar plus any navigation bar. The profile's scroll view must
    /// name its coordinate space `ProfileScroll.space`.
    var pinnedTop: CGFloat = 0

    @Environment(AppModel.self) private var model
    @State private var tab: ProfileTab? = .lane(.posts)
    /// Horizontal scroll position in pages, fractional mid-drag. Drives the
    /// indicator and the height, so both follow the finger.
    @State private var progress: CGFloat = 0
    /// Each page's natural height. The pager is as tall as the page on screen,
    /// blended between neighbours during a drag.
    @State private var heights: [ProfileTab: CGFloat] = [:]
    @State private var openPost: Activity?
    @State private var openProfile: UUID?

    /// Somebody else's profile hides the Likes lane. See `ActivityLane.visible`.
    private var visibleTabs: [ProfileTab] {
        ActivityLane.visible(isSelf: userID == model.me?.id).map(ProfileTab.lane) + [.seeds]
    }

    var body: some View {
        VStack(spacing: 0) {
            // A fixed slot keeps the layout still; the bar drawn in it slides
            // down to stay pinned once the slot scrolls under the top bars.
            //
            // Its own view, because once pinned its offset changes on every
            // frame of a scroll. Measured here, it was `@State` on this view,
            // so each frame re-ran this body and with it the pager and every
            // lane. Now a frame only redraws the 46-point bar.
            ProfileStickyTabBar(tabs: visibleTabs, progress: progress, pinnedTop: pinnedTop) { item in
                withAnimation(.snappy(duration: 0.3)) { tab = item }
            }
            .zIndex(1)
            pager
        }
        .padding(.top, 16)
        .navigationDestination(item: $openProfile) { id in
            PublicProfileView(userID: id)
        }
        .navigationDestination(item: $openPost) { activity in
            PostDetailView(activity: activity)
        }
    }

    private var pager: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(visibleTabs) { item in
                    page(item)
                        .frame(maxWidth: .infinity, alignment: .top)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                            heights[item] = $0
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .containerRelativeFrame(.horizontal)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .id(item)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollIndicators(.hidden)
        .scrollPosition(id: $tab)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.x / max(geometry.containerSize.width, 1)
        } action: { _, value in
            progress = value
        }
        .frame(height: currentHeight, alignment: .top)
        .clipped()
    }

    @ViewBuilder
    private func page(_ item: ProfileTab) -> some View {
        let index = CGFloat(visibleTabs.firstIndex(of: item) ?? 0)
        let isActive = Int(index) == Int(progress.rounded())
        // Only the page on screen, and its neighbour mid-drag, draw their
        // rows. The pager lays every page out at full height, side by side,
        // and none of them are lazy in it (the scroll view they sit in runs
        // the other way), so a profile used to build and scroll every row of
        // all four lanes to show one. The others keep their stores and their
        // measured height, so the pager neither refetches nor jumps.
        let isOnScreen = abs(index - progress) < 1
        switch item {
        case .lane(let lane):
            ProfileLanePage(userID: userID, lane: lane, reloadToken: reloadToken,
                            isActive: isActive, isOnScreen: isOnScreen,
                            restingHeight: heights[item],
                            onOpenPost: { openPost = $0 },
                            onOpenProfile: { openProfile = $0 })
        case .seeds:
            ProfileSeedsPage(userID: userID, reloadToken: reloadToken, isActive: isActive,
                             isOnScreen: isOnScreen, restingHeight: heights[item])
        }
    }

    private var currentHeight: CGFloat {
        let tabs = visibleTabs
        guard !tabs.isEmpty else { return 200 }
        let clamped = min(max(progress, 0), CGFloat(tabs.count - 1))
        let lower = Int(clamped.rounded(.down))
        let upper = min(lower + 1, tabs.count - 1)
        let fraction = clamped - CGFloat(lower)
        let a = heights[tabs[lower]] ?? 200
        let b = heights[tabs[upper]] ?? 200
        return max(200, a + (b - a) * fraction)
    }

}

/// The profile's tab bar, in a fixed 46-point slot, sliding down to stay
/// pinned under the top bars once the slot scrolls beneath them.
private struct ProfileStickyTabBar: View {
    var tabs: [ProfileTab]
    var progress: CGFloat
    var pinnedTop: CGFloat
    var onSelect: (ProfileTab) -> Void

    /// How far the bar is pushed down to stay pinned. Clamped inside the
    /// geometry closure, so while the slot is still below the bars it stays 0
    /// and nothing is written at all.
    @State private var stick: CGFloat = 0

    var body: some View {
        // A fixed slot keeps the layout still; the bar drawn in it slides.
        Color.clear
            .frame(height: 46)
            .onGeometryChange(for: CGFloat.self) {
                max(0, pinnedTop - $0.frame(in: .named(ProfileScroll.space)).minY)
            } action: { stick = $0 }
            .overlay(alignment: .top) {
                tabBar
                    .background(alignment: .bottom) {
                        // Pinned, the bar also fills the strip above it, so rows
                        // do not scroll by behind the status and navigation bars.
                        Color(.systemBackground)
                            .frame(height: 46 + (stick > 0 ? pinnedTop : 0))
                    }
                    .offset(y: stick)
            }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Array(tabs.enumerated()), id: \.element) { index, item in
                // Nearest page wins, so the icon turns over at the half-way
                // point of a drag rather than on release.
                let isCurrent = Int(progress.rounded()) == index
                Button {
                    onSelect(item)
                } label: {
                    Image(systemName: item.symbol)
                        .font(.body.weight(isCurrent ? .bold : .regular))
                        .foregroundStyle(isCurrent ? Color.primary : .secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isCurrent ? [.isSelected, .isButton] : .isButton)
            }
        }
        .frame(height: 46)
        .background(alignment: .bottom) { Divider() }
        // One indicator that slides with the scroll, sitting on the divider.
        .overlay(alignment: .bottomLeading) {
            GeometryReader { proxy in
                let width = proxy.size.width / CGFloat(max(tabs.count, 1))
                Capsule()
                    .fill(Meadow.accent)
                    .frame(width: 44, height: 2)
                    .offset(x: width * progress + (width - 44) / 2,
                            y: proxy.size.height - 2)
            }
            .allowsHitTesting(false)
        }
    }
}

/// One activity lane, owning its own store so it survives tab changes.
private struct ProfileLanePage: View {
    var userID: UUID
    var lane: ActivityLane
    var reloadToken: Int
    /// Only the tab on screen pages. The others sit beside it at the same
    /// height, so they would all read as "near the bottom" at once.
    var isActive: Bool
    /// Off screen, the page holds its place at `restingHeight` instead of
    /// drawing rows. See `ProfileActivityView.page`.
    var isOnScreen: Bool
    var restingHeight: CGFloat?
    var onOpenPost: (Activity) -> Void
    var onOpenProfile: (UUID) -> Void

    @Environment(AppModel.self) private var model
    @State private var store: ProfileActivityStore?
    /// Bumped by a reaction from anywhere else in the app. A lane's *contents*
    /// depend on what you have liked or reposted, so unlike the feed it cannot
    /// just patch a row in place — the row may not be in the list yet.
    @State private var externalReactions = 0

    var body: some View {
        VStack(spacing: 0) {
            if !isOnScreen {
                Color.clear.frame(height: restingHeight ?? 200)
            } else if let store, !store.items.isEmpty {
                LazyVStack(spacing: 0) {
                    ForEach(store.items, id: \.timelineID) { activity in
                        ActivityRow(
                            activity: activity,
                            onLike: { store.toggleLike(activity) },
                            onRepost: { store.toggleRepost(activity) },
                            // A reply opens the thread it answers. See
                            // `Activity.openTarget`.
                            onOpen: { onOpenPost(activity.openTarget) },
                            onOpenProfile: { onOpenProfile(activity.actor.id) },
                            onHidden: { store.hide(activity) })
                        Divider()
                    }
                    if store.hasMore {
                        ProfilePageEnd(isActive: isActive, isLoading: store.isLoadingMore) {
                            await store.loadMore(userID: userID, lane: lane)
                        }
                    }
                }
            } else if let store, !store.isLoading, store.failed {
                LaneRetry { await store.load(userID: userID, lane: lane) }
            } else if let store, !store.isLoading {
                Text(ProfileTab.lane(lane).empty)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 40)
            } else {
                // Only on the first load. A refresh keeps the rows on screen
                // and swaps them when the new ones arrive.
                ProgressView().padding(.vertical, 40)
            }
        }
        .task(id: reloadToken &+ externalReactions) {
            let store = store ?? ProfileActivityStore(backend: model.backend)
            if self.store == nil { self.store = store }
            await store.load(userID: userID, lane: lane)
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
}

/// The seeds somebody has planted, newest first.
private struct ProfileSeedsPage: View {
    var userID: UUID
    var reloadToken: Int
    var isActive: Bool
    /// See `ProfileLanePage.isOnScreen`.
    var isOnScreen: Bool
    var restingHeight: CGFloat?

    @Environment(AppModel.self) private var model
    @State private var seeds: [Seed]?
    @State private var hasMore = true
    @State private var isLoadingMore = false
    @State private var failed = false

    var body: some View {
        VStack(spacing: 0) {
            if !isOnScreen {
                Color.clear.frame(height: restingHeight ?? 200)
            } else if failed, seeds?.isEmpty ?? true {
                LaneRetry { await loadFirst() }
            } else if let seeds, !seeds.isEmpty {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(seeds) { seed in
                        Button {
                            model.open(seed)
                        } label: {
                            SeedRowView(seed: seed)
                        }
                        .buttonStyle(.plain)
                    }
                    if hasMore {
                        ProfilePageEnd(isActive: isActive, isLoading: isLoadingMore) {
                            await loadMore()
                        }
                    }
                }
                .padding(16)
            } else if seeds != nil {
                Text(ProfileTab.seeds.empty)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 40)
            } else {
                ProgressView().padding(.vertical, 40)
            }
        }
        .task(id: reloadToken) { await loadFirst() }
    }

    /// A failed refresh keeps what is already showing.
    private func loadFirst() async {
        let size = ProfileActivityStore.pageSize
        if let fetched = try? await model.backend.recentSeeds(by: userID, limit: size, before: nil) {
            seeds = fetched
            hasMore = fetched.count == size
            failed = false
        } else if !Task.isCancelled {
            failed = seeds?.isEmpty ?? true
            if seeds == nil { seeds = [] }
        }
    }

    private func loadMore() async {
        guard hasMore, !isLoadingMore, let last = seeds?.last else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let size = ProfileActivityStore.pageSize
        guard let fetched = try? await model.backend.recentSeeds(by: userID, limit: size,
                                                                  before: last.createdAt) else { return }
        let seen = Set(seeds?.map(\.id) ?? [])
        seeds? += fetched.filter { !seen.contains($0.id) }
        hasMore = fetched.count == size
    }
}

/// The coordinate space a profile's scroll view names, so the tabs under it
/// can tell where they are on screen.
enum ProfileScroll {
    static let space = "ProfileScroll"

    /// The row of toolbar buttons (back, close, settings) the pinned tabs
    /// must sit beneath. Taller than a bare bar, since the glass buttons are.
    static let toolbarRow: CGFloat = 70

    /// Where the tabs pin, in the scroll view's own coordinates.
    @MainActor
    static func pinnedTop(scrollViewMinY: CGFloat) -> CGFloat {
        let statusBar = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.safeAreaInsets.top }
            .first ?? 0
        return max(0, statusBar - scrollViewMinY) + toolbarRow
    }
}

/// The bottom of a tab's list: asks for the next page once it comes within a
/// screen of the viewport, and shows a spinner while that page loads.
///
/// Measured against the profile's scroll view, not `onAppear`. The pages sit
/// inside a horizontal pager laid out at full height, so every row "appears"
/// at once and `onAppear` would page through a whole history on open.
private struct ProfilePageEnd: View {
    var isActive: Bool
    var isLoading: Bool
    var loadMore: () async -> Void

    @State private var isNear = false

    var body: some View {
        ProgressView()
            .opacity(isLoading ? 1 : 0)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .named(ProfileScroll.space)) else { return false }
                let y = proxy.frame(in: .named(ProfileScroll.space)).minY
                return y < viewport.height * 2
            } action: { isNear = $0 }
            // Keyed on both, so switching to a tab already scrolled to its end
            // pages it without another scroll. The loop covers a page that
            // loads and still leaves the end in reach; capped, so a failing
            // request cannot spin. `isLoading` is not in the key: changing it
            // would cancel the very load that changed it.
            .task(id: Trigger(isNear: isNear, isActive: isActive)) {
                var attempts = 0
                while isNear, isActive, attempts < 5, !Task.isCancelled {
                    await loadMore()
                    attempts += 1
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
    }

    private struct Trigger: Hashable {
        var isNear: Bool
        var isActive: Bool
    }
}

/// A tab under a profile: one of the activity lanes, or the person's seeds.
enum ProfileTab: Hashable, Identifiable {
    case lane(ActivityLane)
    case seeds

    var id: String {
        switch self {
        case .lane(let lane): return lane.title
        case .seeds: return "Seeds"
        }
    }

    var title: String { id }

    var symbol: String {
        switch self {
        case .lane(let lane): return lane.symbol
        case .seeds: return "leaf"
        }
    }

    var empty: String {
        switch self {
        case .lane(let lane): return lane.empty
        case .seeds: return "No seeds planted yet."
        }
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

/// A lane whose first page failed: says so, with a way to ask again.
private struct LaneRetry: View {
    var retry: () async -> Void

    var body: some View {
        Button {
            Task { await retry() }
        } label: {
            Label("Couldn't load this. Tap to retry.", systemImage: "arrow.clockwise")
                .font(.footnote)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .padding(.vertical, 40)
    }
}
