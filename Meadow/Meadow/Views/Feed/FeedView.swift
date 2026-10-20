import SwiftUI

/// The feed.
///
/// Built for a list that never ends: rows are lazy, pages are cursor-based, the
/// next page is asked for two screens early, and the window is capped so a long
/// session cannot grow without limit. Artwork comes from `ArtworkStore`, which
/// is what actually keeps the scroll smooth — covers are decoded once, at the
/// size they are drawn, instead of re-fetched and re-decoded per row.
struct FeedView: View {
    @Environment(AppModel.self) private var model
    @State private var feed: ActivityFeed?
    @State private var openPost: Activity?
    @State private var openProfile: UUID?
    @State private var isSearching = false
    @State private var showInbox = false
    /// "Everyone" picked in the room menu, kept across launches. A room is
    /// remembered as `AppModel.homePlace`; Everyone is the absence of one,
    /// which on its own would be overwritten by the next location fix.
    @AppStorage(ActivityFeed.showsEveryoneKey) private var showsEveryone = false

    var body: some View {
        NavigationStack {
            Group {
                if let feed {
                    content(feed)
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            // Always fills. `EmptyStateView` has no flexible height, so on an
            // empty scope the group collapsed to its intrinsic size and the
            // top inset positioned the header against *that* — which is how
            // the header ended up floating in the middle of the screen.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .safeAreaInset(edge: .top, spacing: 0) {
                if let feed { header(feed) }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $openProfile) { id in
                PublicProfileView(userID: id)
            }
            .navigationDestination(item: $openPost) { activity in
                PostDetailView(activity: activity)
            }
            .navigationDestination(isPresented: $isSearching) {
                FeedSearchView()
            }
            .sheet(isPresented: $showInbox) {
                NotificationInboxView()
            }
            // A tapped push (AppModel+Push). Initial too: a push that launched
            // Meadow set this before the Feed existed.
            .onChange(of: model.pushDestination, initial: true) { _, destination in
                guard let destination else { return }
                model.pushDestination = nil
                showInbox = false
                switch destination {
                case .post(let activity): openPost = activity
                case .profile(let id):    openProfile = id
                case .seed, .resolvePost: break
                }
            }
            // The badge has to be right before anyone opens the inbox, and
            // the moment it is most likely to be stale is the one where the
            // app has just come back.
            .task {
                #if DEBUG
                if Autopilot.scene == .activity { showInbox = true }
                #endif
                await model.notifications.refreshUnreadCount()
            }
            .onReceive(NotificationCenter.default.publisher(for: .meadowDidReact)) { note in
                // Patched in place, never refetched: a like from a profile lane
                // must not throw away the page you have scrolled through.
                if let change = ActivityReactionChange.from(note) { feed?.absorb(change) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .meadowPostDidChange)) { note in
                // Posting happens from the tab bar, which has no reference to
                // this store, so the feed listens rather than the bar reaching
                // in. Folded in, never refetched: the post is already here.
                if let change = PostChange.from(note) { feed?.absorb(change) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .meadowFeedDidChange)) { _ in
                // The demo world finishing its first scatter.
                Task { await feed?.refresh() }
            }
        }
        .task {
            if feed == nil {
                let store = ActivityFeed(backend: model.backend)
                store.place = showsEveryone ? nil : model.homePlace
                feed = store
            }
            guard let feed, feed.items.isEmpty else { return }
            await feed.refresh()
        }
        // The room resolves after a GPS fix and a gazetteer lookup, which is
        // usually a second or two after this screen first draws.
        // Also follows a remembered room that no longer applies being
        // replaced (see `AppModel.refreshPlaces`), unless Everyone was chosen.
        .onChange(of: model.homePlace) { _, room in
            guard !showsEveryone else { return }
            feed?.place = room
        }
    }

    /// You, the mark, and what you are looking at — the arrangement both
    /// references converged on, and for the same reason: the scope is not a
    /// setting you configured, it is the name of the thing on screen, so it
    /// belongs in the header rather than behind a control.
    private func header(_ feed: ActivityFeed) -> some View {
        VStack(spacing: 0) {
            ZStack {
                MeadowMark(height: 22)
                HStack {
                    AvatarView(profile: model.me, size: 32)
                    Spacer()
                    Button { isSearching = true } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 32, height: 32)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Search posts")

                    Button { showInbox = true } label: {
                        Image(systemName: "bell")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 32, height: 32)
                            .contentShape(.rect)
                            .overlay(alignment: .topTrailing) {
                                // A count, not a bare dot: "3 people did
                                // something" is worth opening for in a way
                                // that "something happened" is not.
                                if model.notifications.unreadCount > 0 {
                                    Text(model.notifications.unreadCount, format: .number)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 5).padding(.vertical, 1)
                                        .background(Color.accentColor, in: Capsule())
                                        .offset(x: 6, y: -2)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(model.notifications.unreadCount > 0
                        ? "Activity, \(model.notifications.unreadCount) unread"
                        : "Activity")
                }
            }
            // 32pt frames: past this the glyphs outgrew them and overlapped.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            scopeTabs(feed)
                // Two tabs side by side; at the largest sizes both truncated
                // to a word fragment.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            Divider()
            ToastSlot(top: 8, bottom: 8).padding(.horizontal, 16)
        }
        .background(.bar)
    }

    private func scopeTabs(_ feed: ActivityFeed) -> some View {
        HStack(spacing: 0) {
            ForEach(FeedScope.allCases) { scope in
                let isCurrent = feed.scope == scope
                // The place tab is named by the place, and once you are in it
                // the same tap widens the room. A neighbourhood with four posts
                // a week is deader than a global firehose, so the way out has
                // to be one tap from the thing that is empty.
                if scope == .place, isCurrent, !rooms(feed).isEmpty {
                    Menu {
                        roomOptions(feed)
                    } label: {
                        tabLabel(scope.title(feed.place), isCurrent: true, showsChevron: true)
                    }
                    .accessibilityLabel("Room: \(scope.title(feed.place)). Change.")
                } else {
                    Button {
                        withAnimation(.snappy(duration: 0.22)) { feed.scope = scope }
                    } label: {
                        tabLabel(scope.title(feed.place), isCurrent: isCurrent, showsChevron: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isCurrent ? [.isSelected, .isButton] : .isButton)
                }
            }
        }
        .frame(height: 44)
    }

    private func tabLabel(_ title: String, isCurrent: Bool, showsChevron: Bool) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(isCurrent ? .bold : .regular))
                    .lineLimit(1)
                if showsChevron {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
            }
            .foregroundStyle(isCurrent ? Color.primary : .secondary)
            // The underline is the whole tell: it says which of two words is
            // the live one without colouring either.
            Capsule()
                .fill(isCurrent ? Meadow.accent : .clear)
                .frame(height: 3)
                .frame(maxWidth: 70)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .padding(.horizontal, 8)
    }

    /// Every room you could be in, finest first, plus the whole world.
    private func rooms(_ feed: ActivityFeed) -> [Place] { model.placeChain }

    @ViewBuilder
    private func roomOptions(_ feed: ActivityFeed) -> some View {
        ForEach(rooms(feed)) { room in
            Button {
                showsEveryone = false
                feed.place = room
                model.homePlace = room
            } label: {
                Label("\(room.name)  ·  \(room.level.noun)",
                      systemImage: feed.place == room ? "checkmark" : "mappin.and.ellipse")
            }
        }
        Divider()
        Button {
            showsEveryone = true
            feed.place = nil
        } label: {
            Label("Everyone", systemImage: feed.place == nil ? "checkmark" : "globe")
        }
    }


    @ViewBuilder
    private func content(_ feed: ActivityFeed) -> some View {
        if feed.isLoadingFirstPage {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if feed.items.isEmpty {
            emptyState(feed)
        } else {
            list(feed)
        }
    }

    private func emptyState(_ feed: ActivityFeed) -> some View {
        ScrollView {
            EmptyStateView(
                symbol: "sparkles",
                title: feed.failure == nil ? "Nothing here yet" : "Couldn't load this",
                message: feed.failure ?? feed.scope.emptyMessage(feed.place))
                .padding(.top, 60)
        }
        // Scrollable even when empty, so pull-to-refresh still works — an empty
        // feed is exactly when someone wants to try again.
        .refreshable { await feed.refresh() }
    }

    /// A day of plantings opens its newest song; anything else opens itself.
    private func open(_ activity: Activity) {
        guard case .plantedDay(let day) = activity.payload else {
            openPost = activity
            return
        }
        if let newest = day.seeds.first {
            open(newest, plantedBy: activity)
        } else {
            openProfile = activity.actor.id
        }
    }

    /// One song from a day's strip, opened as its own planted row opens.
    ///
    /// A planting's activity id is its seed's id (002), so the real row, with
    /// its likes and replies, is fetched by that id. Until it lands, or if it
    /// cannot, a planted row built from the seed opens instead.
    private func open(_ seed: Seed, plantedBy day: Activity) {
        let fallback = Activity(id: seed.id, actor: day.actor, createdAt: seed.createdAt,
                                payload: .planted(seed), counts: .init(),
                                placeName: day.placeName)
        Task {
            let real = try? await model.backend.activities(ids: [seed.id]).first
            openPost = real ?? fallback
        }
    }

    private func list(_ feed: ActivityFeed) -> some View {
        ScrollViewReader { proxy in
        ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(feed.items, id: \.timelineID) { activity in
                        ActivityRow(
                            activity: activity,
                            onLike: { feed.toggleLike(activity) },
                            onRepost: { feed.toggleRepost(activity) },
                            onOpen: { open(activity) },
                            onOpenProfile: { openProfile = activity.actor.id },
                            onHidden: { feed.hide(activity) },
                            onOpenSeed: { seed in open(seed, plantedBy: activity) })
                        .id(activity.timelineID)
                        .onAppear { feed.loadMoreIfNeeded(currentItem: activity) }

                        Divider()
                    }

                    if feed.isLoadingMore {
                        ProgressView().padding(.vertical, 20)
                    } else if feed.reachedEnd {
                        Text("You're all caught up.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                    }
                }
        }
        .refreshable { await feed.refresh() }
        #if DEBUG
        .task(id: model.selectedTab) {
            guard Autopilot.scene == .reel, model.selectedTab == .feed,
                  !model.settings.usesMeadowServer else { return }
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled else { return }
            let photos = feed.items.filter {
                if case .text(_, let media, _) = $0.payload { return !media.isEmpty }
                return false
            }
            guard let post = photos.first else { return }
            if post.isLikedByMe { feed.toggleLike(post) }
            withAnimation(.smooth(duration: 0.9)) { proxy.scrollTo(post.timelineID, anchor: .top) }
            Autopilot.mark("feedScroll")
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled else { return }
            if let current = feed.items.first(where: { $0.id == post.id }), !current.isLikedByMe {
                feed.toggleLike(current)
            }
            Autopilot.mark("feedLike")
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled, photos.count > 1 else { return }
            withAnimation(.smooth(duration: 0.8)) { proxy.scrollTo(photos[1].timelineID, anchor: .center) }
        }
        #endif
        }
    }
}
