import SwiftUI

/// One comment: avatar, name over handle over text, and its age on the right.
struct PlayerCommentRow: View, Equatable {
    var comment: SeedComment
    /// Called once the author is muted or blocked, so the list can drop them.
    var onHidden: () -> Void

    /// The comment alone: `onHidden` only ever drops this comment's author.
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.comment == rhs.comment }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            CommentAvatarView(comment: comment, size: 31)
                .accessibilityHidden(true)

            // Hand-set gaps rather than one spacing: Figma gives each line its
            // own line height (10, 18, 20 on 13pt type), and these are what put
            // the baselines where those line heights do.
            VStack(alignment: .leading, spacing: 0) {
                Text(comment.authorDisplayName)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(-0.23)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("@\(comment.authorHandle)")
                    .font(.system(size: 13))
                    .tracking(0.2)
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
                    .padding(.top, 1.5)
                Text(UserTextLinks.attributed(comment.text))
                    .font(.system(size: 13))
                    .tracking(-0.23)
                    .lineSpacing(4.5)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6.5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            // Under the age rather than beside it, so the menu costs the row
            // no width and — at 30pt — no height either.
            VStack(alignment: .trailing, spacing: 0) {
                Text(comment.createdAt.ageCompact)
                    .font(.system(size: 13))
                    .tracking(-0.23)
                    .foregroundStyle(.white.opacity(0.41))
                    .accessibilityLabel(comment.createdAt.relativeShort)
                ModerationMenu(subject: .comment(comment.id), author: comment.author,
                               onHidden: onHidden)
            }
        }
        .padding(.bottom, 10)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(.white.opacity(0.09))
                .frame(height: 1)
        }
    }
}
