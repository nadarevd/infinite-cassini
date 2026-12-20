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
    /// Whose lane this is, which decides what a `PostChange` means here.
    let userID: UUID
    let lane: ActivityLane

    init(backend: MeadowBackend, userID: UUID, lane: ActivityLane) {
        self.backend = backend
        self.userID = userID
        self.lane = lane
    }

    /// A post written, deleted, pinned or replied to anywhere in the app.
    /// Returns true when the lane has to ask the server again instead.
    func absorb(_ change: PostChange) -> Bool {
        if PostTimeline.needsReload(after: change, in: .lane(userID: userID, lane)) { return true }
        PostTimeline.apply(change, to: &items, in: .lane(userID: userID, lane), reachedEnd: !hasMore)
        return false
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
        // At least: a Posts lane's first page carries its pinned post on top
        // of a full page (`PostTimeline.wallPage`).
        hasMore = fetched.count >= Self.pageSize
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
    /// See `ProfileScroll.translucency`: 0 opaque, 1 the sheet's glass.
    var translucency: CGFloat = 0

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
            ProfileStickyTabBar(tabs: visibleTabs, progress: progress, pinnedTop: pinnedTop,
                                translucency: translucency) { item in
                withAnimation(.snappy(duration: 0.3)) { tab = item }
            }
            .zIndex(1)
            pager
        }
        .padding(.top, 16)
        #if DEBUG
        .task {
            // Screenshots of the Seeds tab (demo world only).
            if ProcessInfo.processInfo.environment["MEADOW_PROFILE_TAB"] == "seeds" { tab = .seeds }
        }
        #endif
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
    var translucency: CGFloat = 0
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
                        fill.frame(height: 46 + (stick > 0 ? pinnedTop : 0))
                    }
                    .offset(y: stick)
            }
    }

    /// Opaque on a page and a full-height sheet, as before. Over a partial
    /// sheet's glass it fades out so the glass shows, the divider and the
    /// underline carry the strip, and a bar material takes over once the
    /// strip pins, so rows scrolling under it stay out of the icons' way.
    private var fill: some View {
        ZStack {
            Color(.systemBackground).opacity(1 - translucency)
            Rectangle().fill(.bar).opacity(translucency * min(stick / 12, 1))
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
    /// The day of plantings pushed from a grouped row (`PlantedDayView`).
    @State private var openDay: PlantedDay.ID?

    var body: some View {
        VStack(spacing: 0) {
            if !isOnScreen {
                Color.clear.frame(height: restingHeight ?? 200)
            } else if let store, !store.items.isEmpty {
                LazyVStack(spacing: 0) {
                    // A day with three or more plantings is one row, so a walk
                    // with auto-plant does not bury the person's posts.
                    ForEach(PlantedDayGrouping.entries(store.items, ownerID: userID)) { entry in
                        switch entry {
                        case .activity(let activity):
                            ActivityRow(
                                activity: activity,
                                showsPinned: lane == .posts && activity.isPinned && activity.repostedBy == nil,
                                onLike: { store.toggleLike(activity) },
                                onRepost: { store.toggleRepost(activity) },
                                // A reply opens the thread it answers. See
                                // `Activity.openTarget`.
                                onOpen: { onOpenPost(activity.openTarget) },
                                onOpenProfile: { onOpenProfile(activity.actor.id) },
                                onHidden: { store.hide(activity) })
                        case .plantedDay(let day):
                            PlantedDayRow(day: day,
                                          onOpenSeed: { onOpenPost($0.openTarget) },
                                          onOpenDay: { openDay = day.id },
                                          onOpenProfile: { onOpenProfile(day.ownerID) })
                        }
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
        .navigationDestination(item: $openDay) { dayID in
            if let store {
                PlantedDayView(store: store, dayID: dayID, ownerID: userID, onOpenProfile: onOpenProfile)
            }
        }
        .task(id: reloadToken &+ externalReactions) {
            let store = store ?? ProfileActivityStore(backend: model.backend, userID: userID, lane: lane)
            if self.store == nil { self.store = store }
            await store.load(userID: userID, lane: lane)
            #if DEBUG
            // `MEADOW_PROFILE_DAY=1`: opens the first grouped day, for checks.
            if ProcessInfo.processInfo.environment["MEADOW_PROFILE_DAY"] != nil, lane == .posts, openDay == nil {
                for case .plantedDay(let day) in PlantedDayGrouping.entries(store.items, ownerID: userID) {
                    openDay = day.id
                    break
                }
            }
            #endif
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
        .onReceive(NotificationCenter.default.publisher(for: .meadowPostDidChange)) { note in
            guard let store, let change = PostChange.from(note) else { return }
            if store.absorb(change) { externalReactions &+= 1 }
        }
    }
}

/// The seeds somebody has planted and collected, newest first, split the way
/// the Garden splits them. Since the Feed carries posts only (055), this is
/// where a person's seed activity lives.
private struct ProfileSeedsPage: View {
    enum Mode: String, CaseIterable, Identifiable {
        case planted = "Planted"
        case collected = "Collected"
        var id: String { rawValue }

        var empty: String {
            switch self {
            case .planted:   return "No seeds planted yet."
            case .collected: return "No seeds collected yet."
            }
        }
    }

    var userID: UUID
    var reloadToken: Int
    var isActive: Bool
    /// See `ProfileLanePage.isOnScreen`.
    var isOnScreen: Bool
    var restingHeight: CGFloat?

    @Environment(AppModel.self) private var model
    @State private var mode: Mode = .planted
    @State private var lists: [Mode: SeedList] = [:]

    /// One mode's rows and where to continue from.
    struct SeedList {
        var seeds: [Seed] = []
        var next: Date?
        var hasMore = true
        var failed = false
    }

    var body: some View {
        VStack(spacing: 0) {
            if !isOnScreen {
                Color.clear.frame(height: restingHeight ?? 200)
            } else {
                Picker("Seeds", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                list(lists[mode])
            }
        }
        .task(id: reloadToken) {
            #if DEBUG
            if ProcessInfo.processInfo.environment["MEADOW_SEEDS_MODE"] == "collected" { mode = .collected }
            #endif
            lists = [:]
            await loadFirst(mode)
        }
        .onChange(of: mode) { _, mode in
            guard lists[mode] == nil else { return }
            Task { await loadFirst(mode) }
        }
    }

    @State private var isLoadingMore = false

    @ViewBuilder
    private func list(_ list: SeedList?) -> some View {
        if let list, list.failed, list.seeds.isEmpty {
            LaneRetry { await loadFirst(mode) }
        } else if let list, !list.seeds.isEmpty {
            LazyVStack(alignment: .leading, spacing: 4) {
                ForEach(list.seeds) { seed in
                    Button {
                        model.open(seed)
                    } label: {
                        SeedRowView(seed: seed)
                    }
                    .buttonStyle(.plain)
                }
                if list.hasMore {
                    ProfilePageEnd(isActive: isActive, isLoading: isLoadingMore) {
                        await loadMore(mode)
                    }
                }
            }
            .padding(16)
        } else if list != nil {
            Text(mode.empty)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.vertical, 40)
        } else {
            ProgressView().padding(.vertical, 40)
        }
    }

    private func fetch(_ mode: Mode, before: Date?) async throws -> (seeds: [Seed], next: Date?) {
        let size = ProfileActivityStore.pageSize
        switch mode {
        case .planted:
            let seeds = try await model.backend.recentSeeds(by: userID, limit: size, before: before)
            return (seeds, seeds.count == size ? seeds.last?.createdAt : nil)
        case .collected:
            let page = try await model.backend.collectedSeeds(by: userID, limit: size, before: before)
            return (page.seeds, page.next)
        }
    }

    /// A failed refresh keeps what is already showing.
    private func loadFirst(_ mode: Mode) async {
        if let fetched = try? await fetch(mode, before: nil) {
            lists[mode] = SeedList(seeds: fetched.seeds, next: fetched.next, hasMore: fetched.next != nil)
        } else if !Task.isCancelled {
            var list = lists[mode] ?? SeedList()
            list.failed = list.seeds.isEmpty
            lists[mode] = list
        }
    }

    private func loadMore(_ mode: Mode) async {
        guard var list = lists[mode], list.hasMore, !isLoadingMore, let next = list.next else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        guard let fetched = try? await fetch(mode, before: next) else { return }
        let seen = Set(list.seeds.map(\.id))
        list.seeds += fetched.seeds.filter { !seen.contains($0.id) }
        list.next = fetched.next
        list.hasMore = fetched.next != nil
        lists[mode] = list
    }
}
