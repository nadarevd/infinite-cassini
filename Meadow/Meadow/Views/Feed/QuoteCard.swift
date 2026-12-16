import SwiftUI

/// A post carried inside another post: who wrote it and what it says, in a
/// bordered card under the quoting person's own words.
///
/// It shows the quoted post's own content only. A quote of a quote shows one
/// level, so a chain never nests cards inside cards.
struct QuoteCard: View {
    var quoted: QuotedPost

    var body: some View {
        Group {
            switch quoted {
            case .unavailable:
                Text("This post is unavailable.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            case .post(let post):
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        avatar(post.actor)
                        UserNameLine(actor: post.actor, date: post.createdAt,
                                     font: .footnote, badgeSize: 13)
                    }
                    content(post)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color(.separator), lineWidth: 1)
        }
        .contentShape(.rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Quoted post")
    }

    private func avatar(_ actor: ActivityActor) -> some View {
        ZStack {
            if let url = ProfileMediaFiles.resolve(actor.avatarURL) {
                ArtworkView(url: url, size: 20, cornerRadius: 10)
            } else {
                AvatarPlaceholder(size: 20)
            }
        }
        .frame(width: 20, height: 20)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func content(_ post: Activity) -> some View {
        switch post.payload {
        case .text(let body, let media, let seed):
            if !body.isEmpty { words(body) }
            if !media.isEmpty {
                // Looked at, not operated: a tap on the card opens the post.
                MediaGrid(media: media).allowsHitTesting(false)
            }
            if let seed { song(seed, symbol: "music.note") }
        case .planted(let seed):
            song(seed, symbol: "leaf.fill")
        case .collected(let seed):
            song(seed, symbol: "basket.fill")
        case .questCompleted(let title, _):
            Label("finished “\(title)”", systemImage: "trophy.fill")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        case .reply(let text, _):
            words(text)
        }
    }

    private func words(_ text: String) -> some View {
        Text(UserTextLinks.attributed(text))
            .font(.subheadline)
            .lineLimit(6)
            .fixedSize(horizontal: false, vertical: true)
            // Links inside a card would steal the tap that opens it.
            .allowsHitTesting(false)
    }

    private func song(_ seed: Seed, symbol: String) -> some View {
        Label("\(seed.track.title) · \(seed.track.artistName)", systemImage: symbol)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(2)
    }
}
