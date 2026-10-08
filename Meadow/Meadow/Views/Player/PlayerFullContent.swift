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
                    .equatable()
            }
            .padding(.horizontal, 20)
            .padding(.top, 30)
            .contentShape(.rect)
            .gesture(handle)

            PlayerSeedThread(seed: seed, planter: planter, comments: comments,
                             openPlanter: openPlanter, hideAuthor: hideAuthor,
                             onScrollOffset: onScrollOffset)
                .equatable()
                .padding(.top, 24)
        }
        .overlay(alignment: .bottom) {
            PlayerComposer(target: seed.id, send: send)
                .equatable()
                .padding(.horizontal, 20)
                .padding(.bottom, 17)
        }
    }
}
