import SwiftUI

/// How the stat row sits in its panel. The card and the page used to
/// disagree here; Figma now gives both the same left-aligned row, so there is
/// one case left, kept so the call sites stay put.
enum PlayerChipLayout {
    /// Natural width, left-aligned, 5pt apart.
    case hugging
}

/// Fixed answers for a player drawn from fixture data — the tour's seed sheet —
/// in place of the ones `AppModel` would work out from the live location.
///
/// The tour shows the real panel rather than a picture of it, but nothing in
/// it may reach the model: no fix to measure a distance from, no audio to
/// play, no Apple Music to leave for. With this in the environment the panel
/// reads its verdicts from here and its controls that would leave the tour
/// are drawn but take no touches. Nil everywhere else, so the app's own
/// player behaves exactly as before.
struct PlayerStaging {
    /// Stands in for `AppModel.reach(to:)`.
    var reach: SeedReach
    /// The walk label beside the arrow, already formatted.
    var distance: String
    /// Whether to draw the Apple Music chip. Drawn only: a tour that opens
    /// the Music app has lost its audience.
    var showsAppleMusic = true
}

extension EnvironmentValues {
    @Entry var playerStaging: PlayerStaging? = nil
}

/// One filled capsule in the player: an 18pt icon, a short label, or both.
///
/// Only what you can press gets the fill — the heart, Info, and Collect when
/// it takes the pickups slot. The counts beside them are `PlayerStat`s.
struct PlayerChip: View {
    var icon: Image?
    var text: String?
    var iconTint: Color = .white
    /// Shrinks the icon inside its 18pt slot, for a symbol drawn to its edges
    /// sitting beside Figma icons that keep a margin.
    var iconInset: CGFloat = 0
    var textColor: Color = .white
    var fill: Color = PlayerChip.fill
    /// Figma's 14pt; the heart widens to 21.
    var horizontalInset: CGFloat = 14

    /// A light veil rather than Figma's 0.12 tertiary grey, which vanished
    /// over the more vivid wash. Pinned, not resolved, so it reads the same
    /// over every cover; `edge` gives it a rim for the darkest ones.
    static let fill = Color.white.opacity(0.16)
    static let edge = Color.white.opacity(0.12)
    /// Apple Music's red, dark enough for the white logo (Figma `290:248`).
    static let appleMusicFill = Color(red: 0x2C / 255, green: 0x13 / 255, blue: 0x1B / 255)

    var body: some View {
        PlayerChipLabel(icon: icon, text: text, iconTint: iconTint,
                        iconInset: iconInset, textColor: textColor)
            .padding(text == nil ? EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
                                 : EdgeInsets(top: 7, leading: horizontalInset,
                                              bottom: 7, trailing: horizontalInset))
            .background(fill, in: .capsule)
            .overlay(Capsule().strokeBorder(Self.edge, lineWidth: 0.5))
            .contentShape(.capsule)
    }
}

/// A count under the track that is not a button: no fill, 7pt all round, and
/// read out as one phrase ("19 pickups") rather than an icon and a number.
struct PlayerStat: View {
    var icon: Image
    var text: String
    var accessibilityText: String
    var iconInset: CGFloat = 0

    var body: some View {
        PlayerChipLabel(icon: icon, text: text, iconInset: iconInset)
            .padding(7)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }
}

/// The icon-and-text pair both kinds share, so the stats line up with the
/// buttons beside them to the point.
private struct PlayerChipLabel: View {
    var icon: Image?
    var text: String?
    var iconTint: Color = .white
    var iconInset: CGFloat = 0
    var textColor: Color = .white

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                icon
                    .resizable()
                    .scaledToFit()
                    .padding(iconInset)
                    .frame(width: 18, height: 18)
                    .foregroundStyle(iconTint)
            }
            if let text {
                Text(text)
                    .scaledFont(15)
                    .tracking(-0.23)
                    .foregroundStyle(textColor)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .frame(minHeight: 20)
            }
        }
    }
}

/// The heart. Toggles through `AppModel.toggleLike`, via the host.
struct PlayerLoveChip: View {
    /// Figma's love-button variants, by name.
    enum Variant {
        /// Heart and count.
        case iconAndCount
        /// The count alone.
        case countOnly
        /// The heart alone.
        case iconOnly
    }

    var count: Int
    var isLiked: Bool
    var variant: Variant = .iconAndCount
    /// False when liking is not allowed from here — on the map, a seed you
    /// are too far away to see. The chip dims and a tap runs `explainDisabled`
    /// instead of `action`, because a heart that silently ignores you reads as
    /// broken. Unliking is always allowed.
    var canLike: Bool = true
    var explainDisabled: () -> Void = {}
    var action: () -> Void

    private var isBlocked: Bool { !canLike && !isLiked }

    var body: some View {
        Button(action: isBlocked ? explainDisabled : action) {
            PlayerChip(icon: variant == .countOnly ? nil : heart,
                       text: variant == .iconOnly ? nil : count.compactCount,
                       iconTint: isLiked ? .pink : .white,
                       iconInset: isLiked ? 1.5 : 0)
                .opacity(isBlocked ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isLiked)
        .accessibilityLabel(isLiked ? "Unlike" : "Like")
        .accessibilityHint(isBlocked ? "Get closer to like" : "")
        .accessibilityValue(count == 1 ? "1 like" : "\(count) likes")
    }

    /// Figma has no filled heart, so the liked state is SF's — inset, because
    /// the symbol fills its box edge to edge where the outline keeps a margin.
    private var heart: Image {
        isLiked ? Image(systemName: "heart.fill") : Image(.cardsHeartOutline)
    }
}

/// One row of chips, or at accessibility sizes the counts on a row of their
/// own under the buttons (Figma `293:775`, AX2 card): side by side they
/// clipped.
enum PlayerChipRowLayout {
    static func make(_ size: DynamicTypeSize) -> AnyLayout {
        size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
    }
}

/// The row under the track: what you can press on the left (the heart, Apple
/// Music, Info), what you can only read on the right (pickups or Collect,
/// comments, distance).
///
/// The buttons keep their natural width and the stats give way. Laid out as
/// one run, a long distance ("1.2 km") on a busy seed squeezed the heart
/// until its count clipped.
struct PlayerChipRow: View, Equatable {
    var seed: Seed
    var layout: PlayerChipLayout = .hugging
    var toggleLike: () -> Void
    var collect: () async -> Void
    /// The planter, when known, so Info can offer to report the seed.
    var moderation: ActivityActor? = nil
    var hideSeed: () -> Void = {}
    /// The full song, when the catalogue has one. An icon beside the heart
    /// rather than the red full-width button it replaces, which outshouted
    /// everything else on the panel.
    var appleMusicURL: URL? = nil

    @Environment(AppModel.self) private var model
    @Environment(\.playerStaging) private var staging
    @State private var showsInfo = false

    /// What it draws, not its actions, which act on `seed`.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.seed == rhs.seed && lhs.moderation == rhs.moderation
            && lhs.appleMusicURL == rhs.appleMusicURL
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = PlayerChipRowLayout.make(typeSize)
        layout {
            buttons
                .fixedSize()
                .layoutPriority(1)
            // Stacked, a spacer would stretch the row to fill the panel.
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            stats
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var buttons: some View {
        HStack(spacing: 3) {
            // Map likes are for seeds you can see (80 m); the feed's heart has
            // no such rule. A design choice, not a security boundary.
            PlayerLoveChip(count: seed.likeCount, isLiked: seed.isLikedByMe,
                           canLike: staging != nil || model.visibility(of: seed).isRevealed,
                           explainDisabled: {
                               model.toasts.show("Get closer to like", symbol: "figure.walk")
                           },
                           action: toggleLike)

            if staging?.showsAppleMusic == true {
                PlayerChip(icon: Image(systemName: "apple.logo"), iconInset: 1, fill: PlayerChip.appleMusicFill)
                    .accessibilityHidden(true)
            } else if staging == nil, let appleMusicURL {
                Link(destination: appleMusicURL) {
                    PlayerChip(icon: Image(systemName: "apple.logo"), iconInset: 1, fill: PlayerChip.appleMusicFill)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play on Apple Music")
            }

            if staging == nil, model.offersMyMeadow {
                MyMeadowChip(track: seed.track)
            }

            if staging == nil, model.offersAppleMusicQueue(for: seed.track) {
                AppleMusicQueueChip(track: seed.track)
            }

            Button { showsInfo = true } label: {
                PlayerChip(icon: Image(.information))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Info")
            .accessibilityHint("Time left, where it was planted, and reporting")
            .popover(isPresented: $showsInfo) {
                PlayerInfoPopover(seed: seed, planter: moderation, hideSeed: {
                    showsInfo = false
                    hideSeed()
                })
                    // A popover, not a sheet, even on iPhone: two facts do not
                    // earn a sheet, and one covering the panel would hide the
                    // seed they are about.
                    .presentationCompactAdaptation(.popover)
            }
        }
    }

    /// Every stat at its full width, or, when a far seed's distance
    /// ("5,729 km") leaves no room, without the comment count: the comments
    /// are listed right under the row. Squeezing all three clipped the counts
    /// to a single unreadable glyph each.
    private var stats: some View {
        ViewThatFits(in: .horizontal) {
            statsRow(showsComments: true)
            statsRow(showsComments: false)
        }
    }

    private func statsRow(showsComments: Bool) -> some View {
        HStack(spacing: 0) {
            // The pickups count becomes the way to add to it, but only while
            // collecting would actually work. Every other verdict — too far,
            // no fix, already yours — is not something a chip can fix, so the
            // count stays and `CollectButton` keeps the one copy of the rules.
            let reach = staging?.reach ?? model.reach(to: seed)
            if reach.isCollectable {
                CollectButton(reach: reach, prominence: .chip, collect: collect)
            } else {
                PlayerStat(icon: Image(.accountArrowUp), text: seed.pickUpCount.compactCount,
                           accessibilityText: seed.pickUpCount == 1 ? "1 pickup" : "\(seed.pickUpCount) pickups")
            }

            if showsComments {
                PlayerStat(icon: Image(.commentText), text: seed.commentCount.compactCount,
                           accessibilityText: seed.commentCount == 1 ? "1 comment" : "\(seed.commentCount) comments")
            }

            if let staged = staging?.distance {
                PlayerStat(icon: Image(.locationArrow), text: staged,
                           accessibilityText: "\(staged) away", iconInset: 2)
            } else if let here = model.location.currentCoordinate {
                let distance = seed.distance(from: here).walkLabel
                // Figma draws the arrow at 14pt in the 18pt slot; it fills its
                // box, where the other icons keep a margin.
                PlayerStat(icon: Image(.locationArrow), text: distance,
                           accessibilityText: "\(distance) away", iconInset: 2)
            }
        }
        .lineLimit(1)
        // Never truncated: "5,728…" without its unit says nothing.
        .fixedSize()
    }
}

/// What the Info chip opens: how long the seed has left, where it grows, and
/// the way to report it.
private struct PlayerInfoPopover: View {
    var seed: Seed
    var planter: ActivityActor?
    var hideSeed: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            fact("Time left", seed.timeRemaining.expiryCompact, symbol: "hourglass")
            if let place = seed.placeName {
                fact("Planted in", place, symbol: "mappin.and.ellipse")
            }
            if let planter {
                Divider()
                ModerationMenu(subject: .seed(seed.id), author: planter,
                               onHidden: hideSeed, appearance: .row)
            }
        }
        .padding(16)
        .frame(minWidth: 200, alignment: .leading)
    }

    private func fact(_ title: String, _ value: String, symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.subheadline.weight(.medium))
            }
        } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.meadowGreen)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Love variants") {
    HStack {
        PlayerLoveChip(count: 3, isLiked: false) {}
        PlayerLoveChip(count: 3, isLiked: false, variant: .countOnly) {}
        PlayerLoveChip(count: 3, isLiked: false, variant: .iconOnly) {}
        PlayerLoveChip(count: 4, isLiked: true) {}
    }
    .padding()
    .background(.black)
}

/// Adds the seed's song to the "My Meadow" playlist. A checkmark once it is
/// there; still tappable, because the playlist may have been edited in the
/// Music app since, and the library is what decides.
struct MyMeadowChip: View {
    var track: MusicTrack
    @Environment(AppModel.self) private var model

    var body: some View {
        let added = model.myMeadow.contains(track)
        Button {
            Task { await model.addToMyMeadow(track) }
        } label: {
            PlayerChip(icon: Image(systemName: added ? "checkmark" : "text.badge.plus"))
        }
        .buttonStyle(.plain)
        .disabled(model.myMeadow.isAdding(track))
        .accessibilityLabel(added ? "In \(MyMeadowPlaylist.name)" : "Add to \(MyMeadowPlaylist.name)")
    }
}

/// Puts the song after whatever the Music app is playing. Shown only to
/// Apple Music subscribers, for songs Apple Music has.
struct AppleMusicQueueChip: View {
    var track: MusicTrack
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            Task { await model.addToAppleMusicQueue(track) }
        } label: {
            PlayerChip(icon: Image(systemName: "text.line.last.and.arrowtriangle.forward"))
        }
        .buttonStyle(.plain)
        .disabled(model.appleMusicQueue.isQueueing(track))
        .accessibilityLabel("Add to Apple Music queue")
    }
}
