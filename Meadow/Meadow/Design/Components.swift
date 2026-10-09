import SwiftUI

// MARK: - Artwork

/// Album art with a graceful gradient fallback when offline or missing.
struct ArtworkView: View {
    var url: URL?
    var size: CGFloat
    var cornerRadius: CGFloat = 10

    /// Seeded from the cache so an already-decoded cover paints on the first
    /// frame. Starting empty and settling is what makes a scrolled list look
    /// like it is loading things it already has.
    @State private var image: UIImage?

    private var pixels: CGFloat { size * 3 }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Theme.artworkFallback
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.4))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: "\(url?.absoluteString ?? "")|\(pixels)") { await load() }
    }

    private func load() async {
        guard let url = url.map({ Self.sized($0, pixels: pixels) }) else { image = nil; return }
        if let hit = ArtworkStore.shared.cached(url, maxPixel: pixels) {
            image = hit
            return
        }
        image = await ArtworkStore.shared.image(for: url, maxPixel: pixels)
    }

    /// Asks Apple's artwork server for a cover at the size it is drawn at.
    ///
    /// Catalogue covers are stored as `…/300x300bb.jpg`, and that fixed 300px
    /// was upscaled everywhere a cover is bigger than 100pt on a 3x screen:
    /// the garden grid and the player's hero cover were visibly soft. The
    /// server renders any size named in the last path component, so the URL
    /// is rewritten per use, rounded up to a few sizes so the cache still hits.
    /// URLs from anywhere else pass through untouched.
    static func sized(_ url: URL, pixels: CGFloat) -> URL {
        guard url.host()?.hasSuffix("mzstatic.com") == true,
              url.lastPathComponent.range(of: #"^\d+x\d+bb\.(jpg|png|webp)$"#, options: .regularExpression) != nil
        else { return url }
        let side = [300, 600, 1200, 2000].first { CGFloat($0) >= pixels } ?? 2000
        let ext = url.pathExtension
        return url.deletingLastPathComponent().appendingPathComponent("\(side)x\(side)bb.\(ext)")
    }
}

// MARK: - Avatar

struct AvatarView: View {
    var profile: UserProfile?
    var size: CGFloat

    var body: some View {
        ZStack {
            if let photo = ProfileMediaFiles.resolve(profile?.avatarURL) {
                AsyncImage(url: photo) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    placeholder
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var placeholder: some View { AvatarPlaceholder(size: size) }
}

/// The "no photo yet" avatar: the Meadow mark on neutral grey.
///
/// Initials made a photoless account look like a half-finished profile, and the
/// green gradient competed with the accent everywhere it appeared. A neutral
/// ground with the app's own mark reads as "no photo yet" rather than as a
/// person's identity.
///
/// It lives here rather than being rebuilt per screen because the feed, a
/// profile, a comment and signup all showed a *different* fallback before this
/// — three variants of initials plus the glyph — so the same account looked
/// like a different account depending on where you found it.
struct AvatarPlaceholder: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            Color(.systemGray3)
            MeadowMark(height: size * 0.42, tint: .white)
        }
    }
}

/// Comment authors carry their own denormalized avatar, so they render from
/// the comment rather than needing a profile fetch per row.
struct CommentAvatarView: View {
    var comment: SeedComment
    var size: CGFloat

    var body: some View {
        ZStack {
            if let photo = ProfileMediaFiles.resolve(comment.authorAvatarURL) {
                AsyncImage(url: photo) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    AvatarPlaceholder(size: size)
                }
            } else {
                AvatarPlaceholder(size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

// MARK: - Stat chip

struct StatChip: View {
    var symbol: String
    var value: String
    var label: String

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(Color.accentColor)
            Text(value)
                .font(.headline.monospacedDigit())
                .contentTransition(.numericText())
                // A tile is a quarter of the width; anything that would wrap
                // shrinks instead, so four tiles always stand the same height.
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Meadow.onGlass,
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Meadow.onGlassEdge, lineWidth: 1))
    }
}

// MARK: - Seed identity

/// Track, artist, and the genre and growth chips beneath.
///
/// Shared by the real seed sheet and the tour's, so the tour cannot drift away
/// from the thing it is advertising.
struct SeedIdentityView: View {
    var seed: Seed

    var body: some View {
        VStack(spacing: 3) {
            Text(seed.track.title)
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text(seed.track.artistName)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 6) {
                if let genre = seed.track.genre {
                    Text(genre)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.15), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                }
                Label(seed.growthStage.label, systemImage: seed.growthStage.symbolName)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color(.secondarySystemBackground), in: Capsule())
            }
            .padding(.top, 2)
        }
    }
}

// MARK: - Seed row (garden, profiles)

struct SeedRowView: View {
    var seed: Seed
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(url: seed.track.artworkURL, size: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(seed.track.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(seed.track.artistName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 10) {
                    Label("\(seed.pickUpCount)", systemImage: "basket.fill")
                    Label("\(seed.likeCount)", systemImage: "heart.fill")
                    if let collectedAt = seed.collectedAt {
                        Text(collectedAt.relativeShort)
                    } else {
                        Text(seed.timeRemaining.expiryLabel)
                            .foregroundStyle(seed.timeRemaining < 24 * 3600 ? .orange : .secondary)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if seed.track.previewURL != nil {
                TrackPlayButton(track: seed.track, seed: seed)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Transport

/// Play / pause / loading for one track. Fetching a preview always costs a
/// round trip, so the spinner belongs inside the control rather than being
/// left to each caller to remember.
struct TrackPlayButton: View {
    var track: MusicTrack
    var seed: Seed?
    var size: CGFloat = 26

    @Environment(AppModel.self) private var model

    private var isPlayingThis: Bool {
        model.player.isCurrent(track) && model.player.isPlaying
    }

    var body: some View {
        Button {
            model.player.toggle(track, from: seed)
        } label: {
            ZStack {
                if model.player.isLoading(track) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Color.accentColor)
                } else {
                    Image(systemName: isPlayingThis ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: size))
                        .foregroundStyle(Color.accentColor)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.player.isLoading(track))
        .accessibilityLabel(model.player.isLoading(track) ? "Loading"
                            : isPlayingThis ? "Pause" : "Play")
    }
}

// MARK: - Toasts

struct ToastOverlay: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 8) {
            ForEach(model.toasts.toasts) { toast in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: toast.symbolName)
                        .foregroundStyle(toast.tint)
                    VStack(alignment: .leading, spacing: 6) {
                        // Wraps rather than truncates: at the largest text
                        // sizes two lines cut sentences in half.
                        Text(toast.text)
                            .font(.footnote.weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)
                        if let action = toast.action {
                            Button(action.title) { action.perform() }
                                .font(.footnote.weight(.semibold))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                // A capsule at one line; a wrapped toast keeps its corners
                // instead of clipping text into a pill's round ends.
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .animation(.bouncy, value: model.toasts.toasts)
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    var symbol: String
    var title: String
    var message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 42))
                .foregroundStyle(Color.accentColor.opacity(0.6))
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 24)
    }
}
