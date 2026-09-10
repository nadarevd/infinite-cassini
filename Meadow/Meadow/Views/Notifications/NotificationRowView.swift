import SwiftUI

/// One collapsed line of the inbox.
///
/// The row never composes its own sentence — `notification.message` is the
/// sentence, built once on the model so the inbox and a future push payload
/// cannot say different things about the same event.
struct NotificationRowView: View {
    let notification: MeadowNotification

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            icon

            VStack(alignment: .leading, spacing: 3) {
                Text(notification.message)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let excerpt = notification.excerpt {
                    Text(excerpt)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Text(notification.lastEventAt.relativeShort)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)

            if !notification.isRead {
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 8, height: 8)
                    .padding(.top, 6)
                    // Unread is carried by a coloured dot, which is the whole
                    // signal for anyone who cannot see the colour. The label
                    // says it in words instead of relying on the shape.
                    .accessibilityLabel("Unread")
            }
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
        // One announcement, in reading order, instead of VoiceOver stopping at
        // the icon, the sentence, the excerpt and the dot as four elements.
        .accessibilityElement(children: .combine)
    }

    /// Faces when people did it, a symbol when the world did.
    @ViewBuilder
    private var icon: some View {
        if notification.kind.hasActors, let actor = notification.actors.first {
            ActorAvatarView(actor: actor, size: 38)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: notification.kind.symbolName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Color.accentColor, in: Circle())
                        .offset(x: 4, y: 4)
                }
        } else {
            Image(systemName: notification.kind.symbolName)
                .font(.headline)
                .foregroundStyle(Color.accentColor)
                .frame(width: 38, height: 38)
                .background(Color(.secondarySystemBackground), in: Circle())
        }
    }
}

#Preview {
    let ana = ActivityActor(id: UUID(), displayName: "Ana", handle: "ana")
    let ben = ActivityActor(id: UUID(), displayName: "Ben", handle: "ben")

    return List {
        NotificationRowView(notification: MeadowNotification(
            kind: .liked, subject: .post(id: UUID(), excerpt: "Found this one under a bridge."),
            actors: [ana, ben], actorCount: 5, lastEventAt: .now))
        NotificationRowView(notification: MeadowNotification(
            kind: .followed, subject: .you,
            actors: [ana], actorCount: 1, lastEventAt: .now, isRead: true))
        NotificationRowView(notification: MeadowNotification(
            kind: .grew(.tree), subject: .seed(id: UUID(), title: "Nightcall"),
            actors: [], actorCount: 0, lastEventAt: .now))
        NotificationRowView(notification: MeadowNotification(
            kind: .trending, subject: .seed(id: UUID(), title: "Teardrop"),
            actors: [], actorCount: 0, lastEventAt: .now))
    }
    .listStyle(.plain)
}
