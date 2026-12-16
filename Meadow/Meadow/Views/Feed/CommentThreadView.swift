import SwiftUI

/// The replies under one post, shared by the post's page and every reply page
/// pushed from it, so a reply written three levels down is on the post's page
/// when you come back.
@MainActor
@Observable
final class PostThread {
    var comments: [SeedComment] = []

    /// Replies to the post itself. A reply whose parent is not on the page (its
    /// author hidden from the viewer, or the comment deleted) is shown here
    /// rather than lost.
    var topLevel: [SeedComment] {
        let ids = Set(comments.map(\.id))
        return comments.filter { comment in
            guard let parent = comment.replyToCommentID else { return true }
            return !ids.contains(parent)
        }
    }

    func comment(_ id: UUID) -> SeedComment? {
        comments.first { $0.id == id }
    }

    func replies(to id: UUID) -> [SeedComment] {
        comments.filter { $0.replyToCommentID == id }
    }

    func replyCount(_ id: UUID) -> Int {
        comments.count { $0.replyToCommentID == id }
    }

    /// Likes or unlikes a comment: shown at once, taken back if it does not go.
    func toggleLike(_ id: UUID, backend: MeadowBackend, toasts: ToastCenter) {
        guard let index = comments.firstIndex(where: { $0.id == id }),
              let count = comments[index].likeCount else { return }
        let liked = !comments[index].isLikedByMe
        comments[index].isLikedByMe = liked
        comments[index].likeCount = max(0, count + (liked ? 1 : -1))
        Task {
            do {
                try await backend.setLiked(liked, commentID: id)
            } catch {
                if let index = comments.firstIndex(where: { $0.id == id }),
                   comments[index].isLikedByMe == liked {
                    comments[index].isLikedByMe = !liked
                    comments[index].likeCount = max(0, (comments[index].likeCount ?? 0) + (liked ? -1 : 1))
                }
                toasts.error(error.localizedDescription)
            }
        }
    }

    /// What `id` answers, outermost first. Stops at a missing parent, and at
    /// 50 so bad data cannot loop.
    func ancestors(of id: UUID) -> [SeedComment] {
        var chain: [SeedComment] = []
        var next = comment(id)?.replyToCommentID
        while let parentID = next, let parent = comment(parentID), chain.count < 50 {
            chain.insert(parent, at: 0)
            next = parent.replyToCommentID
        }
        return chain
    }
}

/// One reply in a list: who, what, and the row of actions under it. Tapping the
/// row opens the reply on its own page; the bubble starts an answer to it.
struct PostCommentRow: View {
    var comment: SeedComment
    var replyCount: Int
    /// "Replying to @x" above the text. Off in a list where every row answers
    /// the same thing.
    var showsReplyTarget = false
    /// Draws the line that ties this row to the one below it.
    var continues = false
    var onOpen: () -> Void
    var onReply: () -> Void
    var onLike: () -> Void
    var onHidden: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 4) {
                CommentAvatar(comment: comment, size: 32)
                if continues {
                    Capsule().fill(Color(.separator)).frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                UserNameLine(actor: comment.author, date: comment.createdAt,
                             font: .footnote, badgeSize: 13)
                if showsReplyTarget, let handle = comment.replyToHandle {
                    Text("Replying to @\(handle)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(UserTextLinks.attributed(comment.text))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 20) {
                    Button(action: onReply) {
                        HStack(spacing: 5) {
                            Image(systemName: "bubble.right")
                            if replyCount > 0 {
                                Text("\(replyCount)").monospacedDigit()
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 32, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Reply to \(comment.authorDisplayName)")
                    .accessibilityValue(replyCount == 1 ? "1 reply" : "\(replyCount) replies")

                    if let likes = comment.likeCount {
                        Button(action: onLike) {
                            HStack(spacing: 5) {
                                Image(systemName: comment.isLikedByMe ? "heart.fill" : "heart")
                                    .contentTransition(.symbolEffect(.replace))
                                if likes > 0 {
                                    Text("\(likes)").monospacedDigit()
                                }
                            }
                            .font(.footnote)
                            .foregroundStyle(comment.isLikedByMe ? .pink : .secondary)
                            .frame(minWidth: 44, minHeight: 32, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Like")
                        .accessibilityValue(likes == 1 ? "1 like" : "\(likes) likes")
                        .accessibilityAddTraits(comment.isLikedByMe ? [.isSelected, .isButton] : .isButton)
                    }
                }
            }
            Spacer(minLength: 0)
            ModerationMenu(subject: .comment(comment.id), author: comment.author, onHidden: onHidden)
        }
        .padding(.bottom, continues ? 6 : 0)
        .contentShape(.rect)
        .onTapGesture(perform: onOpen)
        .accessibilityAction(named: "Open reply", onOpen)
    }
}

struct CommentAvatar: View {
    var comment: SeedComment
    var size: CGFloat

    var body: some View {
        ZStack {
            if let url = ProfileMediaFiles.resolve(comment.authorAvatarURL) {
                ArtworkView(url: url, size: size, cornerRadius: size / 2)
            } else {
                AvatarPlaceholder(size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// One reply, opened: what it answers above it, the reply itself at full
/// size, and the replies to it below. The same page again for any of those.
struct CommentThreadView: View {
    var thread: PostThread
    var post: Activity
    var focusID: UUID
    /// Posts a reply to a comment in this thread. False when it did not go.
    var send: (String, SeedComment) async -> Bool

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var isSending = false
    /// Who the composer answers. The opened reply unless a row's bubble chose
    /// one of the replies under it.
    @State private var target: SeedComment?
    @State private var openComment: SeedComment?
    @State private var openProfile: UUID?
    @FocusState private var writing: Bool

    private var focus: SeedComment? { thread.comment(focusID) }

    var body: some View {
        ScrollView {
            if let focus {
                VStack(alignment: .leading, spacing: 14) {
                    context
                    opened(focus)
                    Divider()
                    replies(to: focus)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Reply")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { if let focus { composer(focus) } }
        .navigationDestination(item: $openComment) { comment in
            CommentThreadView(thread: thread, post: post, focusID: comment.id, send: send)
        }
        .navigationDestination(item: $openProfile) { id in
            PublicProfileView(userID: id)
        }
        // Hidden or taken back while open: there is nothing left to show.
        .onChange(of: focus == nil) { _, gone in
            if gone { dismiss() }
        }
    }

    // MARK: - What it answers

    private var context: some View {
        VStack(alignment: .leading, spacing: 0) {
            postRow
            ForEach(thread.ancestors(of: focusID)) { parent in
                PostCommentRow(comment: parent, replyCount: thread.replyCount(parent.id),
                               continues: true,
                               onOpen: { openComment = parent },
                               onReply: { answer(parent) },
                               onLike: { like(parent) },
                               onHidden: { hide(parent.authorID) })
            }
        }
    }

    /// The post, small. Tapping it goes back to its page, which is always
    /// under this one.
    private var postRow: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 4) {
                ZStack {
                    if let url = ProfileMediaFiles.resolve(post.actor.avatarURL) {
                        ArtworkView(url: url, size: 32, cornerRadius: 16)
                    } else {
                        AvatarPlaceholder(size: 32)
                    }
                }
                .frame(width: 32, height: 32)
                .clipShape(Circle())
                Capsule().fill(Color(.separator)).frame(width: 2)
                    .frame(maxHeight: .infinity)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                UserNameLine(actor: post.actor, date: post.createdAt, font: .footnote, badgeSize: 13)
                Text(postSummary)
                    .font(.subheadline)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.bottom, 6)
        .accessibilityElement(children: .combine)
        .accessibilityHint("The post this reply is under")
    }

    private var postSummary: AttributedString {
        switch post.payload {
        case .text(let body, _, _) where !body.isEmpty:
            return UserTextLinks.attributed(body)
        case .planted:
            return AttributedString("planted a seed")
        case .collected:
            return AttributedString("collected a seed")
        default:
            return AttributedString("Post")
        }
    }

    // MARK: - The reply

    private func opened(_ focus: SeedComment) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 4) {
                Button { openProfile = focus.authorID } label: {
                    HStack(spacing: 12) {
                        CommentAvatar(comment: focus, size: 44)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 4) {
                                Text(focus.authorDisplayName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                UserBadges(focus.author, size: 15)
                            }
                            Text("@\(focus.authorHandle)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                ModerationMenu(subject: .comment(focus.id), author: focus.author,
                               onHidden: { hide(focus.authorID) })
            }
            if let handle = focus.replyToHandle {
                Text("Replying to @\(handle)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text(UserTextLinks.attributed(focus.text))
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)
            Text(focus.createdAt.formatted(date: .abbreviated, time: .shortened))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Divider()
            HStack(spacing: 18) {
                if let likes = focus.likeCount {
                    stat(likes, "Likes")
                }
                stat(thread.replyCount(focus.id), "Replies")
            }
            Divider()
            HStack(spacing: 0) {
                Button { answer(focus) } label: {
                    Image(systemName: "bubble.right")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                        .frame(width: 72, height: 40, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reply")
                if focus.likeCount != nil {
                    Button { like(focus) } label: {
                        Image(systemName: focus.isLikedByMe ? "heart.fill" : "heart")
                            .font(.system(size: 18))
                            .foregroundStyle(focus.isLikedByMe ? .pink : .secondary)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 72, height: 40, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Like")
                    .accessibilityAddTraits(focus.isLikedByMe ? [.isSelected, .isButton] : .isButton)
                }
            }
        }
    }

    @ViewBuilder
    private func replies(to focus: SeedComment) -> some View {
        let replies = thread.replies(to: focus.id)
        if replies.isEmpty {
            Text("No replies yet. Say the first thing.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(replies) { reply in
                    PostCommentRow(comment: reply, replyCount: thread.replyCount(reply.id),
                                   onOpen: { openComment = reply },
                                   onReply: { answer(reply) },
                                   onLike: { like(reply) },
                                   onHidden: { hide(reply.authorID) })
                }
            }
        }
    }

    // MARK: - Writing

    private func composer(_ focus: SeedComment) -> some View {
        let answering = target.flatMap { thread.comment($0.id) } ?? focus
        return HStack(spacing: 10) {
            TextField("Reply to @\(answering.authorHandle)", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .focused($writing)
                .textFieldStyle(.plain)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Color(.secondarySystemBackground), in: Capsule())

            Button {
                Task { await post(to: answering) }
            } label: {
                if isSending {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.up")
                        .font(.subheadline.weight(.bold))
                }
            }
            .buttonStyle(.glassProminent)
            .disabled(isSending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text("\(value)").font(.subheadline.weight(.semibold)).monospacedDigit()
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func like(_ comment: SeedComment) {
        thread.toggleLike(comment.id, backend: model.backend, toasts: model.toasts)
    }

    private func answer(_ comment: SeedComment) {
        target = comment.id == focusID ? nil : comment
        writing = true
    }

    private func post(to answering: SeedComment) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        writing = false
        isSending = true
        defer { isSending = false }
        if await send(text, answering) {
            target = nil
        } else {
            draft = text
        }
    }

    private func hide(_ authorID: UUID) {
        if target?.authorID == authorID { target = nil }
        thread.comments.removeAll { $0.authorID == authorID }
    }
}
