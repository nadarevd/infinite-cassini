import SwiftUI

/// A seed on the map: album art in a ring that reflects growth stage and
/// collection state, with a little stem so it feels planted.
struct SeedMarkerView: View {
    var seed: Seed
    /// Beyond `GameRules.revealRadius` the marker says a seed is here and
    /// nothing about what it is. The model usually has no artwork to leak by
    /// then anyway; this keeps the look right even when it does.
    var visibility: SeedVisibility = .revealed

    private var ringColor: Color {
        if seed.isCollectedByMe { return .green }
        switch seed.growthStage {
        case .sprout: return .accentColor
        case .bloom:  return Color(red: 0.95, green: 0.60, blue: 0.30)
        case .tree:   return Color(red: 0.95, green: 0.78, blue: 0.30)
        }
    }

    private var artworkSize: CGFloat {
        switch seed.growthStage {
        case .sprout: return 40
        case .bloom:  return 46
        case .tree:   return 52
        }
    }

    /// The planter's Meadow+ skin, drawn *around* the growth ring rather than
    /// instead of it.
    ///
    /// The inner ring is game information — sprout, bloom, tree, and whether
    /// you already have it — so a cosmetic that repainted it would sell the
    /// ability to hide what the map is for. A second, outer ring says who
    /// planted it without taking anything away.
    private var skin: MarkerSkin? {
        seed.planterMarkerSkin == .classic ? nil : seed.planterMarkerSkin
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                artwork
                    .overlay(Circle().stroke(ringColor, lineWidth: 3))
                    .overlay {
                        if let skin {
                            Circle()
                                .stroke(skin.ringColor, lineWidth: 2)
                                .padding(-3.5)
                                .shadow(color: skin.ringColor.opacity(0.6), radius: 3)
                        }
                    }
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)

                if visibility == .mystery {
                    // Growth is still shown: how popular a seed is was never
                    // the secret, the song is.
                } else if seed.isCollectedByMe {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .green)
                        .offset(x: 4, y: -2)
                } else if seed.growthStage != .sprout {
                    Image(systemName: seed.growthStage.symbolName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(4)
                        .background(ringColor, in: Circle())
                        .offset(x: 4, y: -2)
                }
            }
            .overlay(alignment: .topLeading) {
                // Meadow's own seed, even as a mystery: who planted it was
                // never the secret, and a curated pick must not pass for a
                // stranger's.
                if seed.planterIsCurator {
                    CuratorBadge(size: 18, fill: .white, glyph: .black)
                        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                        .offset(x: -5, y: -3)
                }
            }

            // Stem
            Rectangle()
                .fill(ringColor)
                .frame(width: 3, height: 8)
            Circle()
                .fill(ringColor.opacity(0.5))
                .frame(width: 8, height: 4)
                .scaleEffect(x: 1.4)
        }
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let what = visibility == .mystery ? "Something's planted here. Get closer to see what." : seed.track.title
        return seed.planterIsCurator ? "\(what) Curated by Meadow." : what
    }

    @ViewBuilder private var artwork: some View {
        if visibility == .mystery {
            MysterySeedDisc(size: artworkSize, tint: ringColor)
        } else {
            ArtworkView(url: seed.track.artworkURL, size: artworkSize, cornerRadius: artworkSize / 2)
        }
    }
}

/// The face of a seed you are not close enough to see: a frosted, tinted disc
/// with a question mark. No artwork is loaded behind it, so nothing can show
/// through the blur.
struct MysterySeedDisc: View {
    var size: CGFloat
    var tint: Color

    var body: some View {
        Circle()
            .fill(tint.gradient.opacity(0.55))
            .background(.ultraThinMaterial, in: Circle())
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "questionmark")
                    .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 1)
            }
    }
}
