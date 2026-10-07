import SwiftUI

/// Everything about a profile's repeat song: the track and its row, then whose
/// song it is and the conversation. The seed panel's layout (see
/// `PlayerFullContent`) with the place taken out: no planting date, no note,
/// nothing to collect.
///
/// Equatable on what it draws, as `PlayerFullContent` is, and for the same
/// reason.
struct PlayerRepeatFullContent<Handle: Gesture>: View, Equatable {
    var song: RepeatSong
    var thread: RepeatSongThread
    /// On everything above the comments, as in `PlayerFullContent`.
    var handle: Handle
    var openOwner: () -> Void
    var send: (String) async -> Bool
    var hideAuthor: (UUID) -> Void
    var onScrollOffset: (CGFloat) -> Void = { _ in }
    var expansion: CGFloat = 0

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.song == rhs.song && lhs.thread == rhs.thread && lhs.expansion == rhs.expansion
    }

    private static var secondary: Color { Color(red: 0x99 / 255, green: 0x99 / 255, blue: 0x99 / 255) }
    private static var composerClearance: CGFloat { 46 + 17 + 10 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                PlayerTrackRow(track: song.track, repeatSong: song, buttonAlignment: .top,
                               expansion: expansion)
                LivePlaybackProgressBar(track: song.track)
                    .padding(.horizontal, 4)
                    .padding(.top, 7)
                PlayerRepeatChipRow(song: song, commentCount: thread.comments?.count)
            }
            .padding(.horizontal, 20)
            .padding(.top, 30)
            .contentShape(.rect)
            .gesture(handle)

            commentList
                .padding(.top, 24)
        }
        .overlay(alignment: .bottom) {
            // No field to write in while the server has nowhere to keep it.
            if thread.acceptsComments {
                PlayerComposer(target: song.id, send: send)
                    .equatable()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 17)
            }
        }
    }

    // MARK: - Owner

    private var ownerRow: some View {
        Button(action: openOwner) {
            HStack(spacing: 4) {
                AvatarView(profile: song.owner, size: 31)
                    .frame(width: 31, height: 31)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 10) {
                        Text(verbatim: song.owner.displayName)
                            .font(.system(size: 15))
                            .foregroundStyle(.white)
                            .layoutPriority(1)
                        Text(verbatim: song.owner.handleFormatted)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .tracking(0.2)
                    .frame(height: 18)
                    Text("On repeat")
                        .font(.system(size: 13))
                        .foregroundStyle(Self.secondary)
                        .frame(height: 16)
                }
                .lineLimit(1)
                .padding(.leading, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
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

    // MARK: - Comments

    private var commentList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                ownerRow
                Text(thread.comments.map { $0.isEmpty ? "Comments" : "Comments (\($0.count))" } ?? "Comments")
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.43)
                    .foregroundStyle(.white)
                    .frame(height: 22)

                switch thread {
                case .loading:
                    EmptyView()
                case .unavailable:
                    placeholder("Comments on repeat songs are coming soon.")
                case .failed:
                    placeholder("Couldn't load comments. Try again in a moment.")
                case .loaded(let comments) where comments.isEmpty:
                    placeholder("No comments yet. Say something nice.")
                case .loaded(let comments):
                    VStack(spacing: 10) {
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
        .scrollBounceBehavior(.always)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            onScrollOffset(offset)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(.white.opacity(0.5))
    }
}
