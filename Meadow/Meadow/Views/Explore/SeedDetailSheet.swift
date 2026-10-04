import SwiftUI
import CoreLocation

/// Full seed view: track, planter, message, social actions, comments.
struct SeedDetailSheet: View {
    var seed: Seed

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var liveSeed: Seed
    @State private var planter: UserProfile?
    @State private var comments: [SeedComment] = []
    /// The thread failed to load, which is not the same as having none.
    @State private var commentsFailed = false
    @State private var newComment = ""

    init(seed: Seed) {
        self.seed = seed
        _liveSeed = State(initialValue: seed)
    }

    private var distance: CLLocationDistance? {
        model.location.currentCoordinate.map { liveSeed.distance(from: $0) }
    }

    private var reach: SeedReach { model.reach(to: liveSeed) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    statsRow
                    if let message = liveSeed.message {
                        messageBubble(message)
                    }
                    actionRow
                    if let planter {
                        planterRow(planter)
                    } else if let gone = liveSeed.deletedAuthor {
                        DeletedPlanterRow(author: gone, plantedAt: liveSeed.createdAt)
                    }
                    commentsSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
                if let planter {
                    ToolbarItem(placement: .topBarTrailing) {
                        ModerationMenu(subject: .seed(liveSeed.id), author: planter.actor,
                                       onHidden: { dismiss() })
                    }
                }
            }
            .task {
                // A deleted planter has no profile, so no row link and no
                // moderation-by-author either; the seed stays reportable.
                if let planterID = liveSeed.planterID {
                    planter = try? await model.backend.profile(planterID)
                }
                await loadComments()
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                ArtworkView(url: liveSeed.track.artworkURL, size: 150, cornerRadius: 22)
                    .shadow(color: .black.opacity(0.3), radius: 14, y: 8)

                if liveSeed.track.previewURL != nil {
                    Button {
                        model.player.toggle(liveSeed.track, from: liveSeed)
                    } label: {
                        ZStack {
                            if model.player.isLoading(liveSeed.track) {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: model.player.isCurrent(liveSeed.track) && model.player.isPlaying
                                      ? "pause.fill" : "play.fill")
                                    .font(.title3)
                                    .contentTransition(.symbolEffect(.replace))
                            }
                        }
                        .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
                    .clipShape(Circle())
                    .disabled(model.player.isLoading(liveSeed.track))
                    .offset(x: 10, y: 10)
                }
            }
            .padding(.top, 8)

            SeedIdentityView(seed: liveSeed)
        }
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            StatChip(symbol: "basket.fill", value: "\(liveSeed.pickUpCount)", label: "pickups")
            StatChip(symbol: "heart.fill", value: "\(liveSeed.likeCount)", label: "likes")
            StatChip(symbol: "hourglass", value: liveSeed.timeRemaining.expiryCompact, label: "left")
            if let distance {
                StatChip(symbol: "figure.walk", value: distance.walkLabel, label: "away")
            }
        }
    }

    private func messageBubble(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "quote.opening")
                .font(.caption)
                .foregroundStyle(Color.accentColor)
            Text(UserTextLinks.attributed(message))
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Actions

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button {
                Task {
                    await model.toggleLike(liveSeed)
                    liveSeed.isLikedByMe.toggle()
                    liveSeed.likeCount += liveSeed.isLikedByMe ? 1 : -1
                }
            } label: {
                Label("\(liveSeed.likeCount)",
                      systemImage: liveSeed.isLikedByMe ? "heart.fill" : "heart")
                    .frame(minWidth: 44)
            }
            .buttonStyle(.glass)
            .tint(liveSeed.isLikedByMe ? .pink : nil)
            .contentTransition(.symbolEffect(.replace))

            CollectButton(reach: reach, collect: collect)

            if let external = liveSeed.track.externalURL {
                Link(destination: external) {
                    Image(systemName: "arrow.up.right.square")
                        .frame(width: 44)
                }
                .buttonStyle(.glass)
            }
        }
    }

    private func collect() async {
        guard await model.collect(liveSeed) == .collected else { return }
        liveSeed.isCollectedByMe = true
        liveSeed.pickUpCount += 1
    }

    // MARK: - Planter

    private func planterRow(_ planter: UserProfile) -> some View {
        NavigationLink {
            PublicProfileView(userID: planter.id)
        } label: {
            HStack(spacing: 12) {
                AvatarView(profile: planter, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(planter.displayName)
                            .font(.subheadline.weight(.semibold))
                        if planter.isCurator { CuratorBadge(size: 15) }
                    }
                    Text("\(planter.handleFormatted) · planted \(liveSeed.createdAt.relativeShort)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
            .background(Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Comments

    private var commentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comments")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            if commentsFailed {
                Button {
                    Task { await loadComments() }
                } label: {
                    Label("Couldn't load comments. Tap to retry.", systemImage: "arrow.clockwise")
                        .font(.footnote)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            } else if comments.isEmpty {
                Text("No comments yet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            ForEach(comments) { comment in
                HStack(alignment: .top, spacing: 10) {
                    CommentAvatarView(comment: comment, size: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(comment.authorDisplayName)
                                .font(.caption.weight(.semibold))
                            Text("@\(comment.authorHandle) · \(comment.createdAt.relativeShort)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        Text(UserTextLinks.attributed(comment.text))
                            .font(.callout)
                    }
                    Spacer(minLength: 0)
                    ModerationMenu(subject: .comment(comment.id), author: comment.author,
                                   onHidden: { comments.removeAll { $0.authorID == comment.authorID } })
                }
            }

            HStack(spacing: 8) {
                TextField("Add a comment", text: $newComment)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color(.secondarySystemBackground), in: Capsule())
                Button {
                    Task { await submitComment() }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.headline)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .clipShape(Circle())
                .disabled(commentsFailed || newComment.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Send comment")
            }
        }
    }

    private func loadComments() async {
        do {
            comments = try await model.backend.comments(for: liveSeed.id)
            commentsFailed = false
        } catch is CancellationError {
        } catch {
            commentsFailed = true
        }
    }

    private func submitComment() async {
        let text = newComment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        do {
            let comment = try await model.backend.addComment(text, to: liveSeed.id)
            comments.append(comment)
            liveSeed.commentCount += 1
            newComment = ""
        } catch {
            model.toasts.error(error.localizedDescription)
        }
    }
}

/// The planter row for an account that no longer exists: the same shape as
/// the live one, a neutral avatar, and nothing to tap through to.
private struct DeletedPlanterRow: View {
    var author: DeletedAuthor
    var plantedAt: Date

    var body: some View {
        HStack(spacing: 12) {
            AvatarPlaceholder(size: 40)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: author.label)
                    .font(.subheadline.weight(.semibold))
                Text("planted \(plantedAt.relativeShort)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
