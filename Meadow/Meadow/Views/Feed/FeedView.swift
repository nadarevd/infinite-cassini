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
            // The badge has to be right before anyone opens the inbox, and
            // the moment it is most likely to be stale is the one where the
            // app has just come back.
            .task { await model.notifications.refreshUnreadCount() }
            .onReceive(NotificationCenter.default.publisher(for: .meadowDidReact)) { note in
                // Patched in place, never refetched: a like from a profile lane
                // must not throw away the page you have scrolled through.
                if let change = ActivityReactionChange.from(note) { feed?.absorb(change) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .meadowFeedDidChange)) { _ in
                // Posting now happens from the tab bar, which has no reference
                // to this store — so the feed listens rather than the bar
                // reaching in.
                Task { await feed?.refresh() }
            }
        }
        .task {
            if feed == nil {
                let store = ActivityFeed(backend: model.backend)
                store.place = model.homePlace
                feed = store
            }
            guard let feed, feed.items.isEmpty else { return }
            await feed.refresh()
        }
        // The room resolves after a GPS fix and a gazetteer lookup, which is
        // usually a second or two after this screen first draws.
        .onChange(of: model.homePlace) { _, room in
            guard feed?.place == nil else { return }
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
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            scopeTabs(feed)
            Divider()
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
                feed.place = room
                model.homePlace = room
            } label: {
                Label("\(room.name)  ·  \(room.level.noun)",
                      systemImage: feed.place == room ? "checkmark" : "mappin.and.ellipse")
            }
        }
        Divider()
        Button {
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

    private func list(_ feed: ActivityFeed) -> some View {
        ScrollViewReader { proxy in
        ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(feed.items, id: \.timelineID) { activity in
                        ActivityRow(
                            activity: activity,
                            onLike: { feed.toggleLike(activity) },
                            onRepost: { feed.toggleRepost(activity) },
                            onOpen: { openPost = activity },
                            onOpenProfile: { openProfile = activity.actor.id },
                            onHidden: { feed.hide(activity) })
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

/// One item. Switches on the payload and nothing else — which is what makes a
/// new kind of content a case here rather than a change to the feed.
struct ActivityRow: View {
    @Environment(AppModel.self) private var model

    var activity: Activity
    var onLike: () -> Void
    var onRepost: () -> Void
    var onOpen: () -> Void
    var onOpenProfile: () -> Void
    /// The row has been blocked, muted or reported away. The list drops it now
    /// rather than leaving a row that vanishes on the next refresh.
    var onHidden: () -> Void = {}

    private var isReply: Bool {
        if case .reply = activity.payload { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let reposter = activity.repostedBy {
                repostBanner(reposter)
            }
            HStack(alignment: .top, spacing: 10) {
                Button(action: onOpenProfile) { avatar }
                    .buttonStyle(.plain)

                // Tight, and opened up deliberately where it matters. One
                // uniform gap put as much air between the name and the words
                // as between the words and the picture, which reads as three
                // unrelated blocks rather than one post — the name and the
                // sentence belong together, the attachment is separate.
                VStack(alignment: .leading, spacing: 2) {
                    Button(action: onOpenProfile) { header }
                        .buttonStyle(.plain)
                        // Room for the menu, which is overlaid rather than
                        // laid out beside this.
                        .padding(.trailing, 26)
                    payloadBody
                    // No action bar under a reply. A comment carries no likes
                    // or reposts of its own in this schema, so the buttons
                    // would silently act on the parent post instead — a heart
                    // under your own words that likes somebody else's.
                    if !isReply { actions.padding(.top, 10) }
                }
                // An overlay, not a sibling in the header row.
                //
                // The menu needs a 30pt tap target and the name line is only
                // about 20pt tall, so as a row sibling it became the tallest
                // thing in that row and set its height — leaving ten points of
                // dead space under the name that no `spacing:` value could
                // remove. That was the loose gap between the handle and the
                // post's own words.
                .overlay(alignment: .topTrailing) {
                    ModerationMenu(subject: activity.reportSubject,
                                   author: activity.actor,
                                   onHidden: onHidden)
                        .offset(y: -5)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contentShape(.rect)
        // Every post opens, not only the ones carrying a seed. A photo, a clip
        // or a plain sentence is still a post with replies underneath it.
        .onTapGesture(perform: onOpen)
    }

    /// Sits above the avatar, not beside the name.
    ///
    /// It used to render inside the text column between the avatar and the
    /// display name, where it read as part of the author's identity — so a
    /// repost and an original post looked alike until you parsed the words.
    /// Above the row it is the first thing the eye lands on, and the leading
    /// inset aligns it with the content column, because the line describes the
    /// post rather than the person who wrote it.
    ///
    /// "You" rather than your own handle: on your wall every repost is yours,
    /// so printing the handle you already know spends the line on the one fact
    /// that was never in question.
    private func repostBanner(_ reposter: ActivityActor) -> some View {
        let who = reposter.id == model.me?.id ? "You" : reposter.handleFormatted
        return Label("\(who) reposted", systemImage: "arrow.2.squarepath")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, Self.contentInset)
    }

    /// Avatar and the gap after it: where the post's own content column starts.
    static let avatarSize: CGFloat = 40
    static let contentInset: CGFloat = avatarSize + 10

    private var avatar: some View {
        ZStack {
            if let url = ProfileMediaFiles.resolve(activity.actor.avatarURL) {
                ArtworkView(url: url, size: Self.avatarSize, cornerRadius: Self.avatarSize / 2)
            } else {
                AvatarPlaceholder(size: Self.avatarSize)
            }
        }
        .frame(width: Self.avatarSize, height: Self.avatarSize)
        .clipShape(Circle())
    }

    private var header: some View {
        HStack(spacing: 5) {
            Text(activity.actor.displayName)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
if activity.actor.isPremium, BetaMode.showsPaidFeatures {
    // Small enough to sit on the name's own line without
    // pushing the handle and the timestamp off the end.
    MemberBadge(size: 14)
}
            Text(activity.actor.handleFormatted)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text("·").foregroundStyle(.tertiary)
            Text(activity.createdAt.relativeShort)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var payloadBody: some View {
        switch activity.payload {
        case .planted(let seed):
            // Names the room, never the point, and offers no Collect. A feed
            // that printed coordinates would be a better map than the map, with
            // no walking involved — which is the whole thing this must not be.
            verb(activity.placeName.map { "planted a seed in \($0)" } ?? "planted a seed",
                 symbol: "leaf.fill")
            trackCard(seed).padding(.top, 8)
        case .collected(let seed):
            verb(activity.placeName.map { "collected a seed in \($0)" } ?? "collected a seed",
                 symbol: "basket.fill")
            trackCard(seed).padding(.top, 8)
        case .questCompleted(let title, let reward):
            verb("finished “\(title)”", symbol: "trophy.fill")
            if QuestFactory.rewardsAreGranted {
                Text(reward).font(.footnote).foregroundStyle(.secondary)
            }
        case .text(let text, let media, let seed):
            if !text.isEmpty {
                // No line limit: paragraphs are the point, and a post that
                // truncates its own body is a preview, not a post.
                Text(UserTextLinks.attributed(text))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !media.isEmpty { MediaGrid(media: media).padding(.top, 8) }
            if let seed { trackCard(seed).padding(.top, 8) }
        case .reply(let text, let parent):
            // Who was answered, the answer, then a quiet quote of what was
            // answered — the order you read it in.
            verb("replied to \(parent.actor.handleFormatted)",
                 symbol: "arrow.turn.up.left")
            Text(UserTextLinks.attributed(text))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            parentQuote(parent).padding(.top, 6)
        }
    }

    /// What a reply was answering, quoted small.
    ///
    /// Indented behind a rule rather than boxed like a track card: it is
    /// context, and a second card of equal weight would make each reply read
    /// as two posts stacked.
    private func parentQuote(_ parent: Activity) -> some View {
        HStack(spacing: 10) {
            Capsule()
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(parent.actor.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                switch parent.payload {
                case .text(let body, _, let seed):
                    if !body.isEmpty {
                        Text(body)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                    if let seed { quotedTrack(seed) }
                case .planted(let seed), .collected(let seed):
                    quotedTrack(seed)
                default:
                    EmptyView()
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func quotedTrack(_ seed: Seed) -> some View {
        HStack(spacing: 8) {
            ArtworkView(url: seed.track.artworkURL, size: 28, cornerRadius: 5)
            Text("\(seed.track.title) · \(seed.track.artistName)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func verb(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
    }

    private func trackCard(_ seed: Seed) -> some View {
        SeedCard(track: seed.track)
    }

    /// Reply, repost, like — the order both references use, and the one
    /// people's thumbs already know.
    private var actions: some View {
        HStack(spacing: 0) {
            action(symbol: "bubble.right", count: activity.counts.comments,
                   isOn: false, tint: .secondary, label: "Replies", action: onOpen)
            Spacer(minLength: 8)
            action(symbol: "arrow.2.squarepath", count: activity.counts.reposts,
                   isOn: activity.isRepostedByMe, tint: Meadow.accent,
                   label: "Repost", action: onRepost)
            Spacer(minLength: 8)
            action(symbol: activity.isLikedByMe ? "heart.fill" : "heart",
                   count: activity.counts.likes,
                   isOn: activity.isLikedByMe, tint: .pink,
                   label: "Like", action: onLike)
            Spacer(minLength: 8)
            ShareLink(item: activity.shareText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(.secondary)
                    .compactHitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Share")
        }
        // Spread across the content column the way X spaces its row, ending a
        // little short of the edge so Share does not crowd the margin.
        .padding(.trailing, 8)
    }

    private func action(symbol: String, count: Int?, isOn: Bool, tint: Color,
                        label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    // Sized explicitly rather than by text style. At
                    // `.subheadline` the glyph matched its own count label,
                    // which made the whole row read as a caption; the icon is
                    // the tap target and should look like one.
                    .font(.system(size: 16, weight: .regular))
                    .contentTransition(.symbolEffect(.replace))
                if let count, count > 0 {
                    Text("\(count)")
                        .font(.footnote)
                        .monospacedDigit()
                }
            }
            .foregroundStyle(isOn ? tint : .secondary)
            .compactHitTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
    }
}

private extension View {
    /// Keeps a small control's layout compact (about 20pt tall, like X) while
    /// its touch target stays 44pt: the extra height is added for hit testing
    /// and taken back out of the layout.
    func compactHitTarget() -> some View {
        self
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
            .padding(.vertical, -12)
    }
}

extension Activity {
    /// What the share sheet sends: the words and, for a seed, the song's link.
    var shareText: String {
        let actor = actor.displayName
        switch payload {
        case .text(let text, _, let seed):
            return [text.isEmpty ? nil : "\(actor): “\(text)”", seed?.track.externalURL?.absoluteString]
                .compactMap { $0 }.joined(separator: "\n")
        case .planted(let seed), .collected(let seed):
            let song = "\(seed.track.title) by \(seed.track.artistName)"
            return [song, seed.track.externalURL?.absoluteString].compactMap { $0 }.joined(separator: "\n")
        case .reply(let text, _):
            return "\(actor): “\(text)”"
        case .questCompleted(let title, _):
            return "\(actor) finished “\(title)” on Meadow"
        }
    }
}
