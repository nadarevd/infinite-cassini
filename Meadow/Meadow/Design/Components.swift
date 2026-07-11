import SwiftUI

// MARK: - Artwork

/// Album art with a graceful gradient fallback when offline or missing.
struct ArtworkView: View {
    var url: URL?
    var size: CGFloat
    var cornerRadius: CGFloat = 10

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            default:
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
    }
}

// MARK: - Avatar

struct AvatarView: View {
    var profile: UserProfile?
    var size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(profile?.bannerStyle.gradient
                          ?? BannerStyle.meadow.gradient)
            Image(systemName: profile?.avatarSymbol ?? "person.fill")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(.white)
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
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                Button {
                    model.player.toggle(seed.track)
                } label: {
                    Image(systemName: model.player.isCurrent(seed.track) && model.player.isPlaying
                          ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Now playing bar (tab view bottom accessory)

struct NowPlayingBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let track = model.player.nowPlaying {
            HStack(spacing: 10) {
                ArtworkView(url: track.artworkURL, size: 34, cornerRadius: 6)
                VStack(alignment: .leading, spacing: 1) {
                    Text(track.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text("\(track.artistName) · preview")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    model.player.toggle(track)
                } label: {
                    Image(systemName: model.player.isPlaying ? "pause.fill" : "play.fill")
                }
                .buttonStyle(.plain)
                Button {
                    model.player.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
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
