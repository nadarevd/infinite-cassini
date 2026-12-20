import SwiftUI

/// The page: everything about the seed. The track as the hero, then who
/// planted it and the conversation, with the planter's note pinned at its head.
///
/// Equatable on what it draws, not on its actions or handle. Without that,
/// every frame of a held drag re-evaluated the whole panel and every comment
/// in it, though only the panel's frame had changed. The actions act on
/// values that are compared here (`seed`, `planter`), or read the player's
/// live state, so the copies kept from an earlier frame are never stale.
struct PlayerPageContent: View, Equatable {
    var seed: Seed
    /// Loaded alongside the comments; nil until then, and the row waits.
    var planter: UserProfile?
    /// The planter fetch failed; the row stops looking like it is loading.
    var planterFailed = false
    var commentsLoaded = true
    var comments: [SeedComment]
    var openPlanter: () -> Void
    var toggleLike: () -> Void
    var collect: () async -> Void
    /// Posts a comment, and what it answers.
    var send: (String, CommentReply?) async -> Bool
    /// Someone was muted or blocked from a comment; drop what they wrote.
    var hideAuthor: (UUID) -> Void
    /// The seed itself was reported or its planter blocked.
    var hideSeed: () -> Void
    /// How far the page is scrolled, 0 at rest and negative when pulled down
    /// past the top. Pulling down at the top returns to the card: the page
    /// is one scroll, so it has no drag handle of its own.
    var onScrollOffset: (CGFloat) -> Void = { _ in }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.seed == rhs.seed && lhs.planter == rhs.planter && lhs.planterFailed == rhs.planterFailed && lhs.commentsLoaded == rhs.commentsLoaded && lhs.comments == rhs.comments
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The page's height, for `PlayerPageMetrics`.
    @State private var height: CGFloat = 0
    @State private var replying = CommentReplyDraft()

    private var metrics: PlayerPageMetrics {
        PlayerPageMetrics(height: height, isAccessibilitySize: typeSize.isAccessibilitySize)
    }

    var body: some View {
        PlayerSeedThread(seed: seed, header: song, planter: planter, planterFailed: planterFailed, commentsLoaded: commentsLoaded, comments: comments,
                         openPlanter: openPlanter, hideAuthor: hideAuthor,
                         onScrollOffset: onScrollOffset,
                         viewerID: model.me?.id,
                         reply: { [replying] comment in replying.target = .comment(comment) })
            .equatable()
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .overlay(alignment: .bottom) {
                PlayerComposer(target: seed.id,
                               send: { [replying, seed, viewer = model.me?.id] text in
                                   await send(text, SeedReplyPrompt.reply(seed: seed, viewer: viewer,
                                                                          answering: replying.target))
                               },
                               prompt: SeedReplyPrompt.composer(seed: seed, viewer: model.me?.id),
                               replying: replying)
                    .equatable()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 17)
            }
    }

    /// The song on top and the people below, apart: Figma sets 34pt between
    /// them so the stats read as the song's and the planter as the start of
    /// the conversation.
    private var song: some View {
        VStack(alignment: .leading, spacing: 9) {
            PlayerTrackRow(track: seed.track, seed: seed, isHero: true, heroCover: metrics.cover)
            LivePlaybackProgressBar(track: seed.track, showsVolume: metrics.showsVolume)
                .padding(.horizontal, 4)
                .padding(.top, 7)
                // The Music app's remote and volume are one group, the chips
                // the next: the same gap the card leaves above its actions.
                .padding(.bottom, model.isAppleMusic(seed.track) ? 8 : 0)
            // Reporting lives in Info rather than as a "…" on the planter
            // row, which reads as the profile link's twin.
            PlayerChipRow(seed: seed,
                          toggleLike: toggleLike, collect: collect,
                          moderation: planter.flatMap { $0.id == seed.planterID ? $0.actor : nil },
                          hideSeed: hideSeed,
                          appleMusicURL: seed.track.externalURL)
                .equatable()
        }
        .padding(.horizontal, 20)
        .padding(.top, metrics.top)
    }
}

/// How the page's hero fits its height. Figma's 220pt cover leaves a 667pt
/// screen (iPhone SE) only the comments' header above the composer, so short
/// pages take a smaller cover and less air on top; accessibility sizes, with
/// three lines of title and larger counts, take the smallest.
struct PlayerPageMetrics: Equatable {
    var cover: CGFloat
    var top: CGFloat
    /// The Music app's volume slider under its transport. Left off the
    /// shortest phones, where it would push the thread under the composer;
    /// the side buttons still work there.
    var showsVolume = true

    init(height: CGFloat, isAccessibilitySize: Bool) {
        // 0 before the first layout: draw as Figma does, then settle.
        switch height {
        case 0, 780...: (cover, top) = (220, 30)  // iPhone 17 and up
        case 700..<780: (cover, top) = (170, 22)  // iPhone 13 mini
        default: (cover, top, showsVolume) = (120, 14, false) // iPhone SE
        }
        if isAccessibilitySize { cover = min(cover, 140) }
    }
}
