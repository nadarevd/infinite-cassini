import SwiftUI

/// A seed on the map: album art in a ring that reflects growth stage and
/// collection state, with a little stem so it feels planted.
struct SeedMarkerView: View {
    var seed: Seed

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

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                ArtworkView(url: seed.track.artworkURL, size: artworkSize, cornerRadius: artworkSize / 2)
                    .overlay(Circle().stroke(ringColor, lineWidth: 3))
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)

                if seed.isCollectedByMe {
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

            // Stem
            Rectangle()
                .fill(ringColor)
                .frame(width: 3, height: 8)
            Circle()
                .fill(ringColor.opacity(0.5))
                .frame(width: 8, height: 4)
                .scaleEffect(x: 1.4)
        }
    }
}
