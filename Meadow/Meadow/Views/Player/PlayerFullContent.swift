import SwiftUI

/// Everything about the seed: the track and its row, then who planted it and
/// the conversation, with the planter's note pinned at its head.
///
/// Generic over the drag handle so the panel can hand its own gesture to the
/// part that should carry it — see `handle`.
///
/// Equatable on what it draws, not on its actions or handle. Without that,
/// every frame of a held drag re-evaluated the whole panel and every comment
/// in it, though only the panel's frame had changed. The actions act on
/// values that are compared here (`seed`, `planter`), or read the player's
/// live state, so the copies kept from an earlier frame are never stale.
struct PlayerFullContent<Handle: Gesture>: View, Equatable {
    var seed: Seed
    /// Loaded alongside the comments; nil until then, and the row waits.
    var planter: UserProfile?
    var comments: [SeedComment]
    /// Attached to everything above the comments, and only that. On the whole
    /// panel the comments' scroll view won every swipe; this way the top half
    /// drags and the bottom half scrolls.
    var handle: Handle
    var openPlanter: () -> Void
    var toggleLike: () -> Void
    var collect: () async -> Void
    var send: (String) async -> Bool
    /// Someone was muted or blocked from a comment; drop what they wrote.
    var hideAuthor: (UUID) -> Void
    /// The seed itself was reported or its planter blocked.
    var hideSeed: () -> Void
    /// How far the thread is scrolled, 0 at rest and negative when pulled
    /// down past the top. The panel expands and collapses on it.
    var onScrollOffset: (CGFloat) -> Void = { _ in }
    /// 0 at the full panel, 1 at full screen. The track row follows it into
    /// the hero layout, which only the expanded size has.
    var expansion: CGFloat = 0

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.seed == rhs.seed && lhs.planter == rhs.planter
            && lhs.comments == rhs.comments && lhs.expansion == rhs.expansion
    }

    private static var planted: Color { Color(red: 0x99 / 255, green: 0x99 / 255, blue: 0x99 / 255) }

    /// Room the floating composer takes over the end of the list: its 46pt,
    /// the 17pt under it, and a little air so the last comment clears it.
    private static var composerClearance: CGFloat { 46 + 17 + 10 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The song on top and the people below, apart: Figma sets 34pt
            // between them so the stats read as the song's and the planter as
            // the start of the conversation.
            VStack(alignment: .leading, spacing: 9) {
                PlayerTrackRow(track: seed.track, seed: seed, buttonAlignment: .top,
                               expansion: expansion)
                LivePlaybackProgressBar(track: seed.track)
                    .padding(.horizontal, 4)
                    .padding(.top, 7)
                // Reporting lives in Info rather than as a "…" on the
                // planter row, which reads as the profile link's twin.
                PlayerChipRow(seed: seed,
                              toggleLike: toggleLike, collect: collect,
                              moderation: planter.flatMap { $0.id == seed.planterID ? $0.actor : nil },
                              hideSeed: hideSeed,
                              appleMusicURL: seed.track.externalURL)
            }
            .padding(.horizontal, 20)
            .padding(.top, 30)
            .contentShape(.rect)
            .gesture(handle)

            commentList
                .padding(.top, 24)
        }
        .overlay(alignment: .bottom) {
            PlayerComposer(target: seed.id, send: send)
                .equatable()
                .padding(.horizontal, 20)
                .padding(.bottom, 17)
        }
    }

    // MARK: - Planter

    @ViewBuilder
    private var planterRow: some View {
        // A deleted planter keeps the row's shape so the thread does not
        // jump, but it is plain text: there is no profile left to open.
        if let gone = seed.deletedAuthor {
            planterIdentity(name: gone.label, handle: nil, badges: nil) { AvatarPlaceholder(size: 31) }
                .accessibilityElement(children: .combine)
        } else {
            Button(action: openPlanter) {
                HStack(spacing: 4) {
                    planterIdentity(name: planter?.displayName ?? " ",
                                    handle: planter?.handleFormatted,
                                    badges: UserBadges(isOfficial: planter?.isOfficial ?? seed.planterIsOfficial,
                                                       isCurator: planter?.isCurator ?? seed.planterIsCurator,
                                                       isPremium: planter?.isPremium ?? false,
                                                       size: 15, onDark: true)) {
                        AvatarView(profile: planter, size: 31)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 14, height: 20)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens their profile")
        }
    }

    private func planterIdentity<Avatar: View>(name: String, handle: String?, badges: UserBadges?,
                                               @ViewBuilder avatar: () -> Avatar) -> some View {
        HStack(spacing: 4) {
            avatar()
                .frame(width: 31, height: 31)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    Text(verbatim: name)
                        .font(.system(size: 15))
                        .foregroundStyle(.white)
                        .layoutPriority(1)
                    // Meadow's own seed says so beside the name, so the
                    // team's pick never reads as a stranger's.
                    if let badges, !badges.isEmpty { badges }
                    if let handle {
                        Text(verbatim: handle)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
                .tracking(0.2)
                .frame(height: 18)
                Text("Planted \(seed.createdAt, format: .relative(presentation: .named))")
                    .font(.system(size: 13))
                    .foregroundStyle(Self.planted)
                    .frame(height: 16)
            }
            .lineLimit(1)
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Comments

    private var note: String? {
        seed.message.flatMap { $0.isEmpty ? nil : $0 }
    }

    private var commentList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                planterRow
                Text(comments.isEmpty ? "Comments" : "Comments (\(comments.count))")
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.43)
                    .foregroundStyle(.white)
                    .frame(height: 22)

                if note == nil && comments.isEmpty {
                    Text("No comments yet — say something nice.")
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.5))
                } else {
                    VStack(spacing: 10) {
                        // The note leads the thread rather than sitting under
                        // the planter's name, but it is not a comment, so the
                        // count above leaves it out.
                        if let note {
                            PlayerPinnedNote(message: note, planter: planter)
                        }
                        ForEach(comments) { comment in
                            PlayerCommentRow(comment: comment) { hideAuthor(comment.authorID) }
                                .equatable()
                        }
                    }
                    .padding(.vertical, 10)
                }
            }
            .padding(.horizontal, 20)
        }
        .contentMargins(.bottom, Self.composerClearance, for: .scrollContent)
        // Always bounces, so a short thread can still be pulled on to expand
        // or collapse the panel.
        .scrollBounceBehavior(.always)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            onScrollOffset(offset)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
