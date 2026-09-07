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
        .task(id: url) { await load() }
    }

    private func load() async {
        guard let url else { image = nil; return }
        if let hit = ArtworkStore.shared.cached(url, maxPixel: pixels) {
            image = hit
            return
        }
        image = await ArtworkStore.shared.image(for: url, maxPixel: pixels)
    }
}

// MARK: - Avatar

struct AvatarView: View {
    var profile: UserProfile?
    var size: CGFloat

    var body: some View {
        ZStack {
            Theme.profilePlaceholder
            if let photo = ProfileMediaFiles.resolve(profile?.avatarURL) {
                AsyncImage(url: photo) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    initials
                }
            } else {
                initials
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var initials: some View {
        Text(profile?.initials ?? "?")
            .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .minimumScaleFactor(0.5)
    }
}

/// Comment authors carry their own denormalized avatar, so they render from
/// the comment rather than needing a profile fetch per row.
struct CommentAvatarView: View {
    var comment: SeedComment
    var size: CGFloat

    private var initials: String {
        let words = comment.authorDisplayName.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var body: some View {
        ZStack {
            Theme.profilePlaceholder
            if let photo = ProfileMediaFiles.resolve(comment.authorAvatarURL) {
                AsyncImage(url: photo) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    label
                }
            } else {
                label
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var label: some View {
        Text(initials)
            .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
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
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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

// MARK: - Now playing bar (tab view bottom accessory)

struct NowPlayingBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let track = model.player.nowPlaying {
            let seed = model.player.nowPlayingSeed

            HStack(spacing: 0) {
                Button {
                    // Handed to the app rather than presented from here. This
                    // bar lives inside the tab bar's accessory, which re-lays
                    // out the moment a sheet appears over it — taking the sheet
                    // it was presenting down with it a frame later.
                    model.openSeed = seed
                } label: {
                    HStack(spacing: 10) {
                        ArtworkView(url: track.artworkURL, size: 34, cornerRadius: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(track.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            HStack(spacing: 3) {
                                Text("\(track.artistName) · preview")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                // Only hint at a destination when there is one.
                                if seed != nil {
                                    Image(systemName: "chevron.up")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(seed == nil)
                .accessibilityLabel(seed == nil ? "Now playing" : "Open seed for \(track.title)")

                TrackPlayButton(track: track, seed: seed, size: 22)

                // Both controls already carry a 44pt target, which is the gap.
                // An extra 14pt on top of that was coming straight out of the
                // title, which is the one thing in this bar worth reading.
                Button {
                    model.player.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop playback")
            }
            .padding(.leading, 12)
        }
    }
}

// MARK: - Toasts

struct ToastOverlay: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 8) {
            ForEach(model.toasts.toasts) { toast in
                HStack(spacing: 8) {
                    Image(systemName: toast.symbolName)
                        .foregroundStyle(toast.tint)
                    Text(toast.text)
                        .font(.footnote.weight(.medium))
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: .capsule)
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
