import SwiftUI

/// One item. Switches on the payload and nothing else — which is what makes a
/// new kind of content a case here rather than a change to the feed.
struct ActivityRow: View {
    @Environment(AppModel.self) private var model

    var activity: Activity
    /// The "Pinned" line, drawn only on its author's Posts tab: the feed
    /// shows posts in time order, where a pin means nothing.
    var showsPinned: Bool = false
    var onLike: () -> Void
    var onRepost: () -> Void
    var onOpen: () -> Void
    var onOpenProfile: () -> Void
    /// The row has been blocked, muted or reported away. The list drops it now
    /// rather than leaving a row that vanishes on the next refresh.
    var onHidden: () -> Void = {}

    private var isReply: Bool {
        if case .reply = activity.payload { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if showsPinned {
                pinnedBanner
            } else if let reposter = activity.repostedBy {
                repostBanner(reposter)
            }
            HStack(alignment: .top, spacing: 10) {
                Button(action: onOpenProfile) { avatar.contentShape(Circle()) }
                    .buttonStyle(.plain)

                // Tight, and opened up deliberately where it matters. One
                // uniform gap put as much air between the name and the words
                // as between the words and the picture, which reads as three
                // unrelated blocks rather than one post — the name and the
                // sentence belong together, the attachment is separate.
                VStack(alignment: .leading, spacing: 2) {
                    // Not a button. In a list the avatar is the only way to
                    // the person; the name, handle and date are part of the
                    // post and open it like the rest of the row. The profile
                    // is on the name once the post is open.
                    header
                        // Room for the menu, which is overlaid rather than
                        // laid out beside this.
                        .padding(.trailing, 26)
                        .accessibilityAction(named: "Open profile", onOpenProfile)
                    payloadBody
                    if !isReply, let quoted = model.views.quotes[activity.id] {
                        QuoteCard(quoted: quoted).padding(.top, 8)
                    }
                    // No action bar under a reply. A comment carries no likes
                    // or reposts of its own in this schema, so the buttons
                    // would silently act on the parent post instead — a heart
                    // under your own words that likes somebody else's.
                    // A pending post has no server id yet: nothing can act on it.
                    if !isReply { actions.padding(.top, 10).disabled(activity.isPending) }
                }
                // An overlay, not a sibling in the header row.
                //
                // The menu needs a 30pt tap target and the name line is only
                // about 20pt tall, so as a row sibling it became the tallest
                // thing in that row and set its height — leaving ten points of
                // dead space under the name that no `spacing:` value could
                // remove. That was the loose gap between the handle and the
                // post's own words.
                .overlay(alignment: .topTrailing) {
                    ModerationMenu(subject: activity.reportSubject,
                                   author: activity.actor,
                                   post: activity,
                                   onHidden: onHidden)
                        .offset(y: -5)
                        .disabled(activity.isPending)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contentShape(.rect)
        // Every post opens, not only the ones carrying a seed. A photo, a clip
        // or a plain sentence is still a post with replies underneath it.
        .onTapGesture(perform: onOpen)
        // On screen for a second is a view; flicked past is not.
        .task(id: activity.id) {
            guard !isReply, !activity.isPending else { return }
            model.views.want(activity.id, in: model)
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            model.views.saw(post: activity.id, by: activity.actor.id, in: model)
        }
    }

    /// Sits above the avatar, not beside the name.
    ///
    /// It used to render inside the text column between the avatar and the
    /// display name, where it read as part of the author's identity — so a
    /// repost and an original post looked alike until you parsed the words.
    /// Above the row it is the first thing the eye lands on, and the leading
    /// inset aligns it with the content column, because the line describes the
    /// post rather than the person who wrote it.
    ///
    /// "You" rather than your own handle: on your wall every repost is yours,
    /// so printing the handle you already know spends the line on the one fact
    /// that was never in question.
    private func repostBanner(_ reposter: ActivityActor) -> some View {
        let isMe = reposter.id == model.me?.id
        return HStack(spacing: 4) {
            Image(systemName: "arrow.2.squarepath")
            Text(isMe ? "You" : reposter.handleFormatted).lineLimit(1)
            // Somebody else's badges travel with their name here too.
            if !isMe { UserBadges(reposter, size: 11) }
            Text("reposted").fixedSize()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.leading, Self.contentInset)
        .accessibilityElement(children: .combine)
    }

    /// Where X puts it: above the row, in the same quiet type as a repost.
    private var pinnedBanner: some View {
        Label("Pinned", systemImage: "pin.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, Self.contentInset)
    }

    /// Avatar and the gap after it: where the post's own content column starts.
    static let avatarSize: CGFloat = 40
    static let contentInset: CGFloat = avatarSize + 10

    private var avatar: some View {
        ZStack {
            if let url = ProfileMediaFiles.resolve(activity.actor.avatarURL) {
                ArtworkView(url: url, size: Self.avatarSize, cornerRadius: Self.avatarSize / 2)
            } else {
                AvatarPlaceholder(size: Self.avatarSize)
            }
        }
        .frame(width: Self.avatarSize, height: Self.avatarSize)
        .clipShape(Circle())
    }

    /// `Name [badges] @handle · date`. The badges are small enough to sit on
    /// the name's own line without pushing the date off the end.
    private var header: some View {
        HStack(spacing: 0) {
            UserNameLine(actor: activity.actor, date: activity.createdAt)
        }
        .contentShape(.rect)
    }

    @ViewBuilder
    private var payloadBody: some View {
        switch activity.payload {
        case .planted(let seed):
            // Names the room, never the point, and offers no Collect. A feed
            // that printed coordinates would be a better map than the map, with
            // no walking involved — which is the whole thing this must not be.
            verb(activity.placeName.map { "planted a seed in \($0)" } ?? "planted a seed",
                 symbol: "leaf.fill")
            trackCard(seed).padding(.top, 8)
        case .collected(let seed):
            verb(activity.placeName.map { "collected a seed in \($0)" } ?? "collected a seed",
                 symbol: "basket.fill")
            trackCard(seed).padding(.top, 8)
        case .questCompleted(let title, let reward):
            verb("finished “\(title)”", symbol: "trophy.fill")
            if QuestFactory.rewardsAreGranted {
                Text(reward).font(.footnote).foregroundStyle(.secondary)
            }
        case .text(let text, let media, let seed):
            if !text.isEmpty {
                // No line limit: paragraphs are the point, and a post that
                // truncates its own body is a preview, not a post.
                Text(UserTextLinks.attributed(text))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !media.isEmpty { MediaGrid(media: media).padding(.top, 8) }
            if let seed { trackCard(seed).padding(.top, 8) }
        case .reply(let text, let parent):
            // Who was answered, the answer, then a quiet quote of what was
            // answered — the order you read it in.
            verb("replied to \(parent.actor.handleFormatted)",
                 symbol: "arrow.turn.up.left")
            Text(UserTextLinks.attributed(text))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            parentQuote(parent).padding(.top, 6)
        }
    }

    /// What a reply was answering, quoted small.
    ///
    /// Indented behind a rule rather than boxed like a track card: it is
    /// context, and a second card of equal weight would make each reply read
    /// as two posts stacked.
    private func parentQuote(_ parent: Activity) -> some View {
        HStack(spacing: 10) {
            Capsule()
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(parent.actor.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                switch parent.payload {
                case .text(let body, _, let seed):
                    if !body.isEmpty {
                        Text(body)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                    if let seed { quotedTrack(seed) }
                case .planted(let seed), .collected(let seed):
                    quotedTrack(seed)
                default:
                    EmptyView()
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func quotedTrack(_ seed: Seed) -> some View {
        HStack(spacing: 8) {
            if seed.isTrackWithheld {
                MysteryFace()
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            } else {
                ArtworkView(url: seed.track.artworkURL, size: 28, cornerRadius: 5)
            }
            Text(seed.isTrackWithheld ? "A mystery seed" : "\(seed.track.title) · \(seed.track.artistName)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func verb(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
    }

    private func trackCard(_ seed: Seed) -> some View {
        SeedCard(track: seed.track)
    }

    /// Reply, repost, like — the order both references use, and the one
    /// people's thumbs already know.
    private var actions: some View {
        HStack(spacing: 0) {
            action(symbol: "bubble.right", count: activity.counts.comments,
                   isOn: false, tint: .secondary, label: "Replies", action: onOpen)
            Spacer(minLength: 8)
            // Two ways to pass a post on: as it is, or inside a post of
            // your own.
            Menu {
                Button(activity.isRepostedByMe ? "Undo repost" : "Repost",
                       systemImage: "arrow.2.squarepath", action: onRepost)
                if model.views.canQuote {
                    Button("Quote", systemImage: "quote.bubble") { model.quoteRequested = activity }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.2.squarepath")
                        .font(.system(size: 16, weight: .regular))
                    if activity.counts.reposts > 0 {
                        Text("\(activity.counts.reposts)").font(.footnote).monospacedDigit()
                    }
                }
                .foregroundStyle(activity.isRepostedByMe ? Meadow.accent : .secondary)
                .compactHitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Repost")
            .accessibilityAddTraits(activity.isRepostedByMe ? [.isSelected, .isButton] : .isButton)
            .sensoryFeedback(.impact(weight: .light), trigger: activity.isRepostedByMe)
            Spacer(minLength: 8)
            action(symbol: activity.isLikedByMe ? "heart.fill" : "heart",
                   count: activity.counts.likes,
                   isOn: activity.isLikedByMe, tint: .pink,
                   label: "Like", action: onLike)
            Spacer(minLength: 8)
            if let views = model.views.posts[activity.id] {
                HStack(spacing: 6) {
                    Image(systemName: "eye").font(.system(size: 16, weight: .regular))
                    if views > 0 {
                        Text(views.compactCount).font(.footnote).monospacedDigit()
                    }
                }
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(views == 1 ? "1 view" : "\(views) views")
                Spacer(minLength: 8)
            }
            ShareLink(item: activity.shareText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(.secondary)
                    .compactHitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Share")
        }
        // Spread across the content column the way X spaces its row, ending a
        // little short of the edge so Share does not crowd the margin.
        .padding(.trailing, 8)
        // The gaps between the buttons belong to the post: a tap that misses
        // an icon opens the post and nothing else.
        .contentShape(.rect)
        .onTapGesture(perform: onOpen)
    }

    private func action(symbol: String, count: Int?, isOn: Bool, tint: Color,
                        label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    // Sized explicitly rather than by text style. At
                    // `.subheadline` the glyph matched its own count label,
                    // which made the whole row read as a caption; the icon is
                    // the tap target and should look like one.
                    .font(.system(size: 16, weight: .regular))
                    .contentTransition(.symbolEffect(.replace))
                if let count, count > 0 {
                    Text("\(count)")
                        .font(.footnote)
                        .monospacedDigit()
                }
            }
            .foregroundStyle(isOn ? tint : .secondary)
            .compactHitTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
    }
}

private extension View {
    /// Keeps a small control's layout compact (about 20pt tall, like X) while
    /// its touch target stays 44pt: the extra height is added for hit testing
    /// and taken back out of the layout.
    func compactHitTarget() -> some View {
        self
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(.rect)
            .padding(.vertical, -12)
    }
}

extension Activity {
    /// What the share sheet sends: the words and, for a seed, the song's link.
    var shareText: String {
        let actor = actor.displayName
        switch payload {
        case .text(let text, _, let seed):
            return [text.isEmpty ? nil : "\(actor): “\(text)”", seed?.track.externalURL?.absoluteString]
                .compactMap { $0 }.joined(separator: "\n")
        case .planted(let seed), .collected(let seed):
            // A mystery has no song to share, and the share must not invent one.
            if seed.isTrackWithheld { return "A mystery seed on Meadow" }
            let song = "\(seed.track.title) by \(seed.track.artistName)"
            return [song, seed.track.externalURL?.absoluteString].compactMap { $0 }.joined(separator: "\n")
        case .reply(let text, _):
            return "\(actor): “\(text)”"
        case .questCompleted(let title, _):
            return "\(actor) finished “\(title)” on Meadow"
        }
    }
}
