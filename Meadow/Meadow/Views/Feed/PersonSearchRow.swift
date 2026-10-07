import SwiftUI

/// One person in the feed search's People section: avatar, name, badges, handle.
struct PersonSearchRow: View {
    var person: ActivityActor
    var onOpen: () -> Void

    private static let avatarSize: CGFloat = 40

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                avatar
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(person.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        UserBadges(person, size: 13)
                    }
                    Text(person.handleFormatted)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens their profile")
    }

    private var avatar: some View {
        ZStack {
            if let url = ProfileMediaFiles.resolve(person.avatarURL) {
                ArtworkView(url: url, size: Self.avatarSize, cornerRadius: Self.avatarSize / 2)
            } else {
                AvatarPlaceholder(size: Self.avatarSize)
            }
        }
        .frame(width: Self.avatarSize, height: Self.avatarSize)
        .clipShape(.circle)
        .accessibilityHidden(true)
    }
}
