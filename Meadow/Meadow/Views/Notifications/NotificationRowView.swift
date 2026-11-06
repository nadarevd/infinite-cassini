import SwiftUI

/// One collapsed line of the inbox.
///
/// Anatomy, left to right: an unread dot in the leading gutter (Mail's
/// convention, so the row itself is never tinted), the face of whoever did it
/// with what they did as a badge, the sentence with the time folded into its
/// end, the subject's own words underneath, and the subject's picture (a cover
/// or a photo) at the trailing edge. Every row names its subject in at least
/// one of those last two places, which is the point of the redesign: "Ana
/// liked your post" alone does not say which.
///
/// The sentence still comes from the model (`message(calling:)`), so the
/// inbox and a future push payload cannot say different things.
struct NotificationRowView: View {
    let notification: MeadowNotification
    var preview = NotificationPreview()
    /// Set when this line stands for several rows (`NotificationGroup`):
    /// the sentence counts them, and the row reads unread until all are read.
    var group: NotificationGroup? = nil
    /// A group's members are showing under it.
    var isExpanded = false

    private var grouped: NotificationGroup? { group?.isGrouped == true ? group : nil }
    private var isRead: Bool { grouped?.isRead ?? notification.isRead }

    static let avatarSize: CGFloat = 46
    static let thumbnailSize: CGFloat = 44
    static let horizontalPadding: CGFloat = 16
    static let spacing: CGFloat = 12
    /// Where the text column starts, for anything that lines up with it.
    static var textLeading: CGFloat { horizontalPadding + avatarSize + spacing }

    var body: some View {
        // Centred, so a one-line row ("Dee followed you") sits level with its
        // face instead of leaving a gap under the text.
        HStack(alignment: .center, spacing: Self.spacing) {
            icon

            VStack(alignment: .leading, spacing: 2) {
                sentence
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let grouped {
                    Label(isExpanded ? "Hide them" : "Show all \(grouped.count)",
                          systemImage: isExpanded ? "chevron.up" : "chevron.down")
                        .labelStyle(.titleAndIcon)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else if let quote = preview.quote {
                    Text(preview.quoteIsSpeech ? "“\(quote)”" : quote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // The separator starts under the text, not under the face, so the
            // faces read as one column.
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }

            if let thumbnail = preview.thumbnail {
                NotificationThumbnail(thumbnail: thumbnail, size: Self.thumbnailSize)
            }
        }
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.vertical, 10)
        .overlay(alignment: .leading) {
            if !isRead {
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 7, height: 7)
                    .padding(.leading, 5)
            }
        }
        .contentShape(.rect)
        // One announcement instead of VoiceOver stopping at the face, the
        // sentence, the quote and the picture as four elements.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(grouped == nil ? "" : (isExpanded ? "Hides them" : "Shows each one"))
    }

    /// The people in semibold, then what they did, then how long ago.
    private var sentence: Text {
        let action = grouped?.action ?? notification.action(calling: preview.subjectNoun)
        let age = Text(notification.lastEventAt.ageCompact).foregroundStyle(.secondary)
        if notification.kind.hasActors {
            let names = Text(notification.actorPhrase).fontWeight(.semibold)
            // One person: their Meadow+ badge rides after the name, as on a
            // post. A group phrase ("Ana and 4 others") names no one person.
            if notification.actorCount == 1, let kind = notification.actors.first?.plusBadge {
                let badge = Text(Image(PlusBadge.asset(kind, size: 16)))
                return Text("\(names) \(badge) \(action)  \(age)")
            }
            return Text("\(names) \(action)  \(age)")
        }
        return Text("\(action)  \(age)")
    }

    private var accessibilityText: String {
        var parts = [grouped?.message ?? notification.message(calling: preview.subjectNoun)]
        if grouped == nil, let quote = preview.quote { parts.append(quote) }
        parts.append(notification.lastEventAt.relativeShort)
        if !isRead { parts.insert("Unread", at: 0) }
        return parts.joined(separator: ", ")
    }

    /// Faces when people did it, a symbol when the world did.
    @ViewBuilder
    private var icon: some View {
        let size = Self.avatarSize
        if notification.kind.hasActors, let actor = notification.actors.first {
            ActorAvatarView(actor: actor, size: size)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: notification.kind.symbolName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(Color.accentColor, in: .circle)
                        .offset(x: 3, y: 3)
                }
        } else {
            Image(systemName: notification.kind.symbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: size, height: size)
                .background(.quaternary, in: .circle)
        }
    }
}

/// The subject's picture at the end of a row: a cover, or a post's first photo.
struct NotificationThumbnail: View {
    let thumbnail: NotificationPreview.Thumbnail
    let size: CGFloat

    @State private var image: UIImage?

    var body: some View {
        switch thumbnail {
        case .artwork(let url):
            ArtworkView(url: url, size: size, cornerRadius: 6)
        case .media(let media):
            ZStack {
                Rectangle().fill(.quaternary)
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                }
                if media.kind == .video {
                    Image(systemName: "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(radius: 2)
                }
            }
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: 6))
            .task(id: media.url) { await load(media.url) }
        }
    }

    private func load(_ stored: URL) async {
        // Re-based like `MediaTile` does: a file URL from an earlier install
        // points into a container that no longer exists.
        guard let url = ProfileMediaFiles.resolve(stored) ?? (stored.isFileURL ? nil : stored) else { return }
        let pixels = size * 3
        image = ArtworkStore.shared.cached(url, maxPixel: pixels)
        if image == nil { image = await ArtworkStore.shared.image(for: url, maxPixel: pixels) }
    }
}

#Preview {
    let ana = ActivityActor(id: UUID(), displayName: "Ana Ruiz", handle: "ana")
    let ben = ActivityActor(id: UUID(), displayName: "Ben", handle: "ben")
    let track = MusicTrack(provider: .previewCatalog, providerTrackID: "1", title: "Nightcall",
                           artistName: "Kavinsky", artworkURL: nil, previewURL: nil)

    List {
        NotificationRowView(
            notification: MeadowNotification(
                kind: .liked, subject: .post(id: UUID(), excerpt: "Found this one under a bridge."),
                actors: [ana, ben], actorCount: 5, lastEventAt: .now.addingTimeInterval(-120)),
            preview: NotificationPreview(quote: "Found this one under a bridge.", quoteIsSpeech: true))
        NotificationRowView(
            notification: MeadowNotification(
                kind: .liked, subject: .post(id: UUID(), excerpt: ""),
                actors: [ben], actorCount: 1, lastEventAt: .now.addingTimeInterval(-3_600)),
            preview: NotificationPreview(subjectNoun: "the song you shared",
                                         quote: "Nightcall · Kavinsky", thumbnail: .artwork(nil)))
        NotificationRowView(notification: MeadowNotification(
            kind: .followed, subject: .you,
            actors: [ana], actorCount: 1, lastEventAt: .now.addingTimeInterval(-7_200), isRead: true))
        NotificationRowView(
            notification: MeadowNotification(
                kind: .grew(.tree), subject: .seed(id: UUID(), title: "Nightcall"),
                actors: [], actorCount: 0, lastEventAt: .now.addingTimeInterval(-90_000), isRead: true),
            preview: NotificationPreview(subjectNoun: "your seed",
                                         quote: NotificationPreview.credit(track), thumbnail: .artwork(nil)))
    }
    .listStyle(.plain)
    .environment(\.defaultMinListRowHeight, 0)
}
