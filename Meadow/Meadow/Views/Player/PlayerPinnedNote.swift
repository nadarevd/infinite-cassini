import SwiftUI

/// The planter's note, pinned at the head of the comments: their avatar, a
/// small "Pinned" line, and two lines of what they said until tapped open.
struct PlayerPinnedNote: View {
    var message: String
    /// Nil until the comments load; the avatar waits with them.
    var planter: UserProfile?

    @State private var isExpanded = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            AvatarView(profile: planter, size: 31)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "pin.fill")
                    Text(planter.map { "Pinned · \($0.displayName)" } ?? "Pinned")
                        .lineLimit(1)
                }
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.5))

                Text(UserTextLinks.attributed(message))
                    .font(.system(size: 13))
                    .tracking(-0.23)
                    .foregroundStyle(.white)
                    .lineLimit(isExpanded ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, 10)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(.white.opacity(0.09))
                .frame(height: 1)
        }
        .contentShape(.rect)
        .onTapGesture {
            withAnimation(.snappy) { isExpanded.toggle() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Pinned note from \(planter?.displayName ?? "the planter"): \(message)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isExpanded ? "Collapses the note" : "Shows the whole note")
    }
}
