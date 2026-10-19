import SwiftUI

/// A seed inside a post: a pill tinted with its own cover's colours, so every
/// seed looks like its song rather than a generic box.
///
/// The gradient runs from the cover's strongest colour to its darkened
/// dominant tone, under a light scrim so white type stays legible on bright
/// covers. Until the palette loads (or when there is no cover) it uses the
/// Meadow fallback palette, so the card never flashes grey.
struct SeedCard: View {
    var track: MusicTrack
    /// Makes the cover and title a button, e.g. to open the seed from a post's
    /// detail. The play button stays its own control either way.
    var onOpen: (() -> Void)? = nil

    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var palette: ArtworkPalette

    static let height: CGFloat = 50
    private static let coverSize: CGFloat = 36

    init(track: MusicTrack, onOpen: (() -> Void)? = nil) {
        self.track = track
        self.onOpen = onOpen
        _palette = State(initialValue: ArtworkPaletteStore.shared.cached(track.artworkURL) ?? .fallback)
    }

    private var isPlaying: Bool { model.player.isCurrent(track) && model.player.isPlaying }
    private var isLoading: Bool { model.player.isLoading(track) }

    var body: some View {
        HStack(spacing: 12) {
            if let onOpen {
                Button(action: onOpen) { identity }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the seed")
            } else {
                identity
            }

            if track.previewURL != nil { playButton }
        }
        // The cover clears the capsule's curve, not just its top and bottom.
        .padding(.leading, 9)
        .padding(.trailing, 9)
        // At accessibility sizes the title and artist wrap, so the pill grows
        // instead of clipping them; its corners stay the 50pt capsule's.
        .frame(height: typeSize.isAccessibilitySize ? nil : Self.height)
        .frame(minHeight: Self.height)
        .padding(.vertical, typeSize.isAccessibilitySize ? 8 : 0)
        .background {
            pill
                .fill(LinearGradient(colors: [palette.colors.first ?? palette.dominant, palette.dominant],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay(pill.fill(.black.opacity(0.22)))
        }
        .overlay(pill.strokeBorder(.white.opacity(0.09), lineWidth: 1))
        .task(id: track.artworkURL) { palette = await ArtworkPaletteStore.shared.palette(for: track.artworkURL) }
    }

    /// A capsule at the standard height; a rounded card once the text wraps.
    private var pill: RoundedRectangle {
        RoundedRectangle(cornerRadius: Self.height / 2, style: .circular)
    }

    /// Cover, title and artist.
    private var identity: some View {
        HStack(spacing: 12) {
            cover
                .shadow(color: .black.opacity(0.35), radius: 4, y: 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.72))
            }
            .foregroundStyle(.white)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(track.isWithheld ? "\(title). \(subtitle)." : "\(track.title) by \(track.artistName)")
    }

    /// A seed you have not revealed arrives without its song (040): the
    /// mystery face and the funnel's words, never a placeholder title.
    @ViewBuilder private var cover: some View {
        if track.isWithheld {
            MysteryFace()
                .frame(width: Self.coverSize, height: Self.coverSize)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        } else {
            ArtworkView(url: track.artworkURL, size: Self.coverSize, cornerRadius: 11)
        }
    }

    private var title: String { track.isWithheld ? "Something's planted here" : track.title }
    private var subtitle: String {
        track.isWithheld ? "Get within \(Int(GameRules.revealRadius)) m to hear it" : track.artistName
    }

    private var playButton: some View {
        Button {
            model.player.toggle(track)
        } label: {
            Group {
                if isLoading {
                    ProgressView().controlSize(.mini).tint(.white)
                } else {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(.white.opacity(0.16), in: Circle())
            .frame(width: 44, height: 44) // touch target, without growing the pill
            .contentShape(Circle())
            .padding(.vertical, -6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Pause preview" : "Play preview")
    }
}
