import SwiftUI

/// One post, opened.
///
/// Pushed rather than sheeted, and built around the post rather than around the
/// seed it may carry. Tapping a row used to open the seed sheet, which only
/// worked for the subset of posts that had a seed — a photo, a clip or a plain
/// sentence had nowhere to go. The seed, when there is one, is a card inside
/// this page like any other attachment.
struct PostDetailView: View {
    var activity: Activity

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var live: Activity
    /// The replies, held where the reply pages pushed from here can reach them.
    @State private var thread = PostThread()
    private var comments: [SeedComment] {
        get { thread.comments }
        nonmutating set { thread.comments = newValue }
    }
    /// A reply opened on its own page.
    @State private var openComment: SeedComment?
    /// The list of people behind the Likes or Reposts count.
    @State private var openReactors: PostReaction?
    /// The quoted post, opened from its card.
    @State private var openQuoted: Activity?
    /// The thread failed to load. Replying stays off until it loads, so a
    /// reply never lands alone in a thread that only looked empty.
    @State private var commentsFailed = false
    @State private var draft = ""
    @State private var isSending = false
    @State private var isLoading = true
    @State private var openProfile: UUID?
    /// The comment being answered, once its Reply is tapped. The server has
    /// taken a reply target since 058 and the seed player has sent one since
    /// 1.0.1; this page sent none, so there was no way to answer one person
    /// under a post and they were never told.
    @State private var replyingTo: SeedComment?
    @FocusState private var writing: Bool

    init(activity: Activity) {
        self.activity = activity
        _live = State(initialValue: activity)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                author
                payload
                if let quoted = model.views.quotes[live.id] {
                    QuoteCard(quoted: quoted)
                        .onTapGesture {
                            if case .post(let post) = quoted { openQuoted = post }
                        }
                }
                timestamp
                Divider()
                counts
                Divider()
                actions
                Divider()
                replies
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        // Dragging the page down takes the keyboard with it; there was no
        // other way to put it away without sending.
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Post")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { composer }
        .navigationDestination(item: $openProfile) { id in
            PublicProfileView(userID: id)
        }
        .navigationDestination(item: $openReactors) { kind in
            PostReactorsView(postID: live.id, kind: kind)
        }
        .navigationDestination(item: $openQuoted) { post in
            PostDetailView(activity: post)
        }
        .navigationDestination(item: $openComment) { comment in
            CommentThreadView(thread: thread, post: live, focusID: comment.id) { text, target in
                await post(text, replyingTo: target)
            }
        }
                .task {
            // Opening a post is a view of it.
            model.views.want(live.id, in: model)
            model.views.saw(post: live.id, by: live.actor.id, in: model)
            await loadComments()
        }
        .onReceive(NotificationCenter.default.publisher(for: .meadowDidReact)) { note in
            guard let change = ActivityReactionChange.from(note),
                  change.activityID == live.id else { return }
            change.apply(to: &live)
        }
        .onReceive(NotificationCenter.default.publisher(for: .meadowPostDidChange)) { note in
            guard let change = PostChange.from(note) else { return }
            switch change {
            // Deleted from this screen's own menu, or anywhere else: there is
            // nothing left to show.
            case .removed(let post) where post.id == live.id:
                dismiss()
            case .pinned(let authorID, let post) where authorID == live.actor.id:
                live.isPinned = post?.id == live.id
            default:
                break
            }
        }
    }

    // MARK: - The post

    private var author: some View {
        HStack(spacing: 4) {
            authorButton
            Spacer(minLength: 0)
            ModerationMenu(subject: live.reportSubject, author: live.actor, post: live,
                           onHidden: { dismiss() })
        }
    }

    private var authorButton: some View {
        Button { openProfile = live.actor.id } label: {
            HStack(spacing: 12) {
                avatar
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(live.actor.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        UserBadges(live.actor, size: 15)
                    }
                    Text(live.actor.handleFormatted)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var avatar: some View {
        ZStack {
            if let url = ProfileMediaFiles.resolve(live.actor.avatarURL) {
                ArtworkView(url: url, size: 44, cornerRadius: 22)
            } else {
                AvatarPlaceholder(size: 44)
            }
        }
        .frame(width: 44, height: 44)
            .clipShape(Circle())
    }

    @ViewBuilder
    private var payload: some View {
        switch live.payload {
        case .planted(let seed):
            verb("planted a seed", symbol: "leaf.fill")
            seedCard(seed)
        case .collected(let seed):
            verb("collected a seed", symbol: "basket.fill")
            seedCard(seed)
        case .questCompleted(let title, let reward):
            verb("finished “\(title)”", symbol: "trophy.fill")
            if QuestFactory.rewardsAreGranted {
                Text(reward).font(.callout).foregroundStyle(.secondary)
            }
        case .text(let body, let media, let seed):
            if !body.isEmpty {
                // Bigger than in the feed. This is the post itself now, not a
                // row competing with fifty others.
                Text(UserTextLinks.attributed(body))
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !media.isEmpty { MediaGrid(media: media) }
            if let seed { seedCard(seed) }
        case .reply(let text, let parent):
            // Reached only if something opens a reply directly — the profile
            // lane opens what it answers instead. See `Activity.openTarget`.
            verb("replied to \(parent.actor.handleFormatted)",
                 symbol: "arrow.turn.up.left")
            Text(UserTextLinks.attributed(text))
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)
            if let seed = parent.seed { seedCard(seed) }
        }
    }

    private func verb(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
    }

    /// The seed as an attachment: still one tap from the full sheet, but no
    /// longer the only thing a post can be about.
    private func seedCard(_ seed: Seed) -> some View {
        SeedCard(track: seed.track) { model.open(seed) }
    }

    private var timestamp: some View {
        Text(live.createdAt.formatted(date: .abbreviated, time: .shortened))
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private var counts: some View {
        HStack(spacing: 18) {
            // A count with people behind it opens the list of them.
            Button { openReactors = .reposts } label: { count(live.counts.reposts, "Reposts") }
                .buttonStyle(.plain)
                .disabled(live.counts.reposts == 0)
            Button { openReactors = .likes } label: { count(live.counts.likes, "Likes") }
                .buttonStyle(.plain)
                .disabled(live.counts.likes == 0)
            count(comments.count, "Replies")
            if let views = model.views.posts[live.id] {
                HStack(spacing: 4) {
                    Text(views.compactCount).font(.subheadline.weight(.semibold)).monospacedDigit()
                    Text("Views").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func count(_ value: Int, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text("\(value)").font(.subheadline.weight(.semibold)).monospacedDigit()
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(minHeight: 36)
        .contentShape(.rect)
    }

    private var actions: some View {
        HStack(spacing: 0) {
            action(symbol: "bubble.right", isOn: false, tint: .secondary,
                   label: "Reply") { writing = true }
            Menu {
                Button(live.isRepostedByMe ? "Undo repost" : "Repost",
                       systemImage: "arrow.2.squarepath") { react(repost: true) }
                if model.views.canQuote {
                    Button("Quote", systemImage: "quote.bubble") { model.quoteRequested = live }
                }
            } label: {
                Image(systemName: "arrow.2.squarepath")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(live.isRepostedByMe ? Meadow.accent : .secondary)
                    .frame(width: 72, height: 40, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Repost")
            .accessibilityAddTraits(live.isRepostedByMe ? [.isSelected, .isButton] : .isButton)
            action(symbol: live.isLikedByMe ? "heart.fill" : "heart",
                   isOn: live.isLikedByMe, tint: .pink, label: "Like") { react(repost: false) }
            Spacer(minLength: 0)
        }
    }

    private func action(symbol: String, isOn: Bool, tint: Color,
                        label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(isOn ? tint : .secondary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 72, height: 40, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
    }

    // MARK: - Replies

    @ViewBuilder
    private var replies: some View {
        if isLoading {
            ProgressView().frame(maxWidth: .infinity).padding(.vertical, 20)
        } else if commentsFailed {
            Button {
                Task { await loadComments() }
            } label: {
                Label("Couldn't load comments. Tap to retry.", systemImage: "arrow.clockwise")
                    .font(.footnote)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
        } else if comments.isEmpty {
            Text("No replies yet. Say the first thing.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
        } else {
            // Replies to the post only. What answers a reply is on that
            // reply's own page, one tap in, with its count on the bubble.
            PostCommentList(comments: thread.topLevel, thread: thread,
                            onOpen: { openComment = $0 }) { comment, continues, chained in
                    PostCommentRow(comment: comment, replyCount: thread.replyCount(comment.id),
                                   continues: continues, compact: chained,
                                   onOpen: { openComment = comment },
                                   onProfile: { openProfile = comment.authorID },
                                   onReply: {
                                       replyingTo = comment
                                       writing = true
                                   },
                                   onLike: {
                                       thread.toggleLike(comment.id, backend: model.backend,
                                                         toasts: model.toasts)
                                   },
                                   onHidden: {
                                       if replyingTo?.authorID == comment.authorID { replyingTo = nil }
                                       comments.removeAll { $0.authorID == comment.authorID }
                                   })
            }
            // The rule above the list already closes the post's actions.
            .padding(.top, -14)
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let replyingTo {
                replyChip(replyingTo)
            }
            composerRow
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func replyChip(_ parent: SeedComment) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "arrowshape.turn.up.left")
                .accessibilityHidden(true)
            Text("Replying to @\(parent.authorHandle)")
                .lineLimit(1)
            Button {
                replyingTo = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel reply")
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }

    private var composerRow: some View {
        HStack(spacing: 10) {
            TextField(replyingTo.map { "Reply to @\($0.authorHandle)" } ?? "Post your reply",
                      text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .focused($writing)
                .textFieldStyle(.plain)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Color(.secondarySystemBackground), in: Capsule())

            Button {
                Task { await send() }
            } label: {
                if isSending {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.up")
                        .font(.subheadline.weight(.bold))
                }
            }
            .buttonStyle(.glassProminent)
            .disabled(isSending || isLoading || commentsFailed
                      || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: - Actions

    private func react(repost: Bool) {
        let before = live
        if repost {
            live.isRepostedByMe.toggle()
            live.counts.reposts = max(0, live.counts.reposts + (live.isRepostedByMe ? 1 : -1))
        } else {
            live.isLikedByMe.toggle()
            live.counts.likes = max(0, live.counts.likes + (live.isLikedByMe ? 1 : -1))
        }
        let now = repost ? live.isRepostedByMe : live.isLikedByMe

        Task {
            do {
                if repost {
                    try await model.backend.setReposted(now, activityID: before.id)
                    ActivityReactionChange(activityID: before.id, reposted: now).post()
                } else {
                    try await model.backend.setLiked(now, activityID: before.id)
                    ActivityReactionChange(activityID: before.id, liked: now).post()
                }
            } catch {
                live = before
                model.toasts.error(error.localizedDescription)
            }
        }
    }

    private func loadComments() async {
        isLoading = true
        defer { isLoading = false }
        do {
            comments = try await model.backend.comments(for: live.id)
            commentsFailed = false
        } catch is CancellationError {
        } catch {
            commentsFailed = true
        }
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let target = replyingTo
        draft = ""
        replyingTo = nil
        writing = false
        if await !post(text, replyingTo: target) {
            draft = text
            // The person may have been hidden meanwhile; only offer them back
            // if their comment is still on the page.
            if let target, comments.contains(where: { $0.id == target.id }) { replyingTo = target }
        }
    }

    /// Posts a reply to the post, or to one comment under it. Shared with the
    /// reply pages. False when it did not go.
    private func post(_ text: String, replyingTo target: SeedComment?) async -> Bool {
        guard let author = model.me else { return false }
        // Optimistic, like every post action: the reply shows now, counts
        // everywhere move, and a failure takes it back and returns the words.
        let pending = SeedComment(id: UUID(), seedID: live.id, authorID: author.id,
                                  authorHandle: author.handle, authorDisplayName: author.displayName,
                                  authorAvatarURL: author.avatarURL, text: text, createdAt: .now,
                                  authorIsCurator: author.isCurator, authorIsOfficial: author.isOfficial,
                                  replyToCommentID: target?.id, replyToUserID: target?.authorID,
                                  replyToHandle: target?.authorHandle)
        comments.append(pending)
        live.counts.comments += 1
        isSending = true
        defer { isSending = false }
        let backend = model.backend
        let parentID = live.id
        let sent = await model.posts.reply(text, to: live, by: author.actor) {
            try await backend.addComment(text, to: parentID, replyingTo: target.map { .comment($0) })
        }.value
        guard let sent else {
            comments.removeAll { $0.id == pending.id }
            live.counts.comments = max(0, live.counts.comments - 1)
            return false
        }
        if let index = comments.firstIndex(where: { $0.id == pending.id }) {
            comments[index] = sent
        }
        return true
    }
}
