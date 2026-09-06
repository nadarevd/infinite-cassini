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
    @State private var selectedSeed: Seed?
    @State private var openProfile: UUID?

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
            .sheet(item: $selectedSeed) { seed in
                SeedDetailSheet(seed: seed)
                    .presentationDetents([.medium, .large])
            }
            .onReceive(NotificationCenter.default.publisher(for: .meadowDidPost)) { _ in
                // Posting now happens from the tab bar, which has no reference
                // to this store — so the feed listens rather than the bar
                // reaching in.
                Task { await feed?.refresh() }
            }
        }
        .task {
            if feed == nil { feed = ActivityFeed(backend: model.backend) }
            guard let feed, feed.items.isEmpty else { return }
            await feed.refresh()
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
                Button {
                    withAnimation(.snappy(duration: 0.22)) { feed.scope = scope }
                } label: {
                    VStack(spacing: 8) {
                        Text(scope.title)
                            .font(.subheadline.weight(isCurrent ? .bold : .regular))
                            .foregroundStyle(isCurrent ? Color.primary : .secondary)
                        // The underline is the whole tell: it says which of two
                        // equal words is the live one without colouring either.
                        Capsule()
                            .fill(isCurrent ? Meadow.accent : .clear)
                            .frame(height: 3)
                            .frame(maxWidth: 56)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isCurrent ? [.isSelected, .isButton] : .isButton)
            }
        }
        .frame(height: 44)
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
                message: feed.failure ?? feed.scope.emptyMessage)
                .padding(.top, 60)
        }
        // Scrollable even when empty, so pull-to-refresh still works — an empty
        // feed is exactly when someone wants to try again.
        .refreshable { await feed.refresh() }
    }

    private func list(_ feed: ActivityFeed) -> some View {
        ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(feed.items) { activity in
                        ActivityRow(
                            activity: activity,
                            onLike: { feed.toggleLike(activity) },
                            onRepost: { feed.toggleRepost(activity) },
                            onOpen: { selectedSeed = activity.seed },
                            onOpenProfile: { openProfile = activity.actor.id })
                        .onAppear { feed.loadMoreIfNeeded(currentItem: activity) }

                        Divider().padding(.leading, 68)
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
    }
}

/// One item. Switches on the payload and nothing else — which is what makes a
/// new kind of content a case here rather than a change to the feed.
struct ActivityRow: View {
    var activity: Activity
    var onLike: () -> Void
    var onRepost: () -> Void
    var onOpen: () -> Void
    var onOpenProfile: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onOpenProfile) { avatar }
                .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                if let reposter = activity.repostedBy {
                    Label("\(reposter.displayName) reposted", systemImage: "arrow.2.squarepath")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Button(action: onOpenProfile) { header }
                    .buttonStyle(.plain)
                payloadBody
                actions
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(.rect)
        .onTapGesture { if activity.seed != nil { onOpen() } }
    }

    private var avatar: some View {
        Circle()
            .fill(Theme.profilePlaceholder)
            .overlay {
                if let url = ProfileMediaFiles.resolve(activity.actor.avatarURL) {
                    ArtworkView(url: url, size: 44, cornerRadius: 22)
                } else {
                    Text(activity.actor.initials)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(Circle())
    }

    private var header: some View {
        HStack(spacing: 5) {
            Text(activity.actor.displayName)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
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
            verb("planted a seed", symbol: "leaf.fill")
            trackCard(seed)
        case .collected(let seed):
            verb("collected a seed", symbol: "basket.fill")
            trackCard(seed)
        case .questCompleted(let title, let reward):
            verb("finished “\(title)”", symbol: "trophy.fill")
            Text(reward).font(.footnote).foregroundStyle(.secondary)
        case .text(let text, let media, let seed):
            if !text.isEmpty {
                // No line limit: paragraphs are the point, and a post that
                // truncates its own body is a preview, not a post.
                Text(text)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !media.isEmpty { MediaGrid(media: media) }
            if let seed { trackCard(seed) }
        }
    }

    private func verb(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
    }

    private func trackCard(_ seed: Seed) -> some View {
        HStack(spacing: 10) {
            ArtworkView(url: seed.track.artworkURL, size: 48, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(seed.track.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(seed.track.artistName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Reply, repost, like — the order both references use, and the one
    /// people's thumbs already know.
    private var actions: some View {
        HStack(spacing: 0) {
            action(symbol: "bubble.right", count: activity.counts.comments,
                   isOn: false, tint: .secondary, label: "Replies", action: onOpen)

            action(symbol: activity.isRepostedByMe ? "arrow.2.squarepath" : "arrow.2.squarepath",
                   count: activity.counts.reposts,
                   isOn: activity.isRepostedByMe, tint: Meadow.accent,
                   label: "Repost", action: onRepost)

            action(symbol: activity.isLikedByMe ? "heart.fill" : "heart",
                   count: activity.counts.likes,
                   isOn: activity.isLikedByMe, tint: .pink,
                   label: "Like", action: onLike)

            Spacer(minLength: 0)
        }
        .padding(.top, 4)
    }

    private func action(symbol: String, count: Int?, isOn: Bool, tint: Color,
                        label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .contentTransition(.symbolEffect(.replace))
                if let count, count > 0 {
                    Text("\(count)").monospacedDigit()
                }
            }
            .font(.subheadline)
            .foregroundStyle(isOn ? tint : .secondary)
            // A wide, even target: these sit close together and a miss is a
            // like you did not mean.
            .frame(minWidth: 68, minHeight: 36, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
    }
}
