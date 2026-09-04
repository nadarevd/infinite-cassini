import SwiftUI

/// A miniature of the real seed sheet, sized for the tour's phone.
struct TourSeedSheet: View {
    var seed: Seed

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(.white.opacity(0.35))
                .frame(width: 30, height: 3)
                .padding(.top, 7)

            VStack(spacing: 9) {
                ArtworkView(url: seed.track.artworkURL, size: 78, cornerRadius: 12)
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 4)

                VStack(spacing: 2) {
                    Text(seed.track.title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                    Text(seed.track.artistName)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.6))
                }

                if let message = seed.message {
                    Text("“\(message)”")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 14)
                }

                HStack(spacing: 12) {
                    stat("basket.fill", "\(seed.pickUpCount)")
                    stat("heart.fill", "\(seed.likeCount)")
                    stat("figure.walk", "18 m")
                }

                Text("Collect")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(Meadow.accent, in: Capsule())
                    .padding(.horizontal, 18)
            }
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18, style: .continuous)
                .fill(Color(white: 0.11)))
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        }
    }

    private func stat(_ symbol: String, _ value: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 8))
            Text(value).font(.system(size: 10, weight: .medium))
        }
        .foregroundStyle(.white.opacity(0.65))
    }
}
