import SwiftUI

/// A miniature of the garden tab — the payoff the tour is selling.
struct TourGardenView: View {
    private let seeds = Array(TourFixtures.collected.prefix(8))

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                Text("Garden")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)

                HStack(spacing: 0) {
                    segment("Planted", selected: false)
                    segment("Collected", selected: true)
                }
                .background(Color.white.opacity(0.08), in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.top, 34)
            .padding(.bottom, 10)

            VStack(spacing: 0) {
                ForEach(Array(seeds.enumerated()), id: \.offset) { index, seed in
                    row(seed)
                    if index < seeds.count - 1 {
                        Rectangle()
                            .fill(.white.opacity(0.07))
                            .frame(height: 1)
                            .padding(.leading, 48)
                    }
                }
            }
            .padding(.horizontal, 12)

            Spacer(minLength: 0)
        }
        .background(Color(white: 0.07))
    }

    private func segment(_ title: String, selected: Bool) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(selected ? .black : .white.opacity(0.6))
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.clear), in: Capsule())
    }

    private func row(_ seed: Seed) -> some View {
        HStack(spacing: 9) {
            ArtworkView(url: seed.track.artworkURL, size: 34, cornerRadius: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text(seed.track.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(seed.track.artistName)
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "play.circle.fill")
                .font(.system(size: 15))
                .foregroundStyle(Meadow.accent)
        }
        .padding(.vertical, 7)
    }
}
