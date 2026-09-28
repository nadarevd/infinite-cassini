import SwiftUI

/// Marker for several seeds sharing a spot: the newest artwork on top with the
/// others peeking out behind it, plus a count.
struct ClusterMarkerView: View {
    var cluster: SeedCluster
    /// Which seeds in the cluster are still a mystery from here. Those show a
    /// `MysterySeedDisc` rather than their artwork, card for card.
    var isMystery: (Seed) -> Bool = { _ in false }

    private var ringColor: Color {
        cluster.containsCollected ? .green : .accentColor
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    // Two hints of depth behind the top card.
                    ForEach(Array(cluster.seeds.dropFirst().prefix(2).enumerated()), id: \.element.id) { index, seed in
                        face(of: seed, size: 42)
                            .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1.5))
                            .offset(x: CGFloat(index + 1) * 5, y: CGFloat(index + 1) * -4)
                            .opacity(0.85 - Double(index) * 0.25)
                    }

                    face(of: cluster.representative, size: 46)
                        .overlay(Circle().stroke(ringColor, lineWidth: 3))
                        .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                }

                Text("\(cluster.seeds.count)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(ringColor, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.7), lineWidth: 1))
                    .offset(x: 12, y: -4)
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
        .accessibilityLabel("\(cluster.seeds.count) seeds planted here")
    }

    @ViewBuilder private func face(of seed: Seed, size: CGFloat) -> some View {
        if isMystery(seed) {
            MysterySeedDisc(size: size, tint: ringColor)
        } else {
            ArtworkView(url: seed.track.artworkURL, size: size, cornerRadius: size / 2)
        }
    }
}
