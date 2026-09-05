import SwiftUI

/// The seed sheet as the app presents it, risen from the bottom edge of the
/// screen — the same artwork, identity, stat tiles and message bubble, so what
/// the tour shows is what opens on the map afterwards.
///
/// It shares `SeedIdentityView` and `StatChip` with the real sheet rather than
/// restating them, which is the only way a mock stays true to its subject.
/// What it drops is everything with nowhere to go before an account exists:
/// the planter, the comments, and the close button. Collect is the way on.
struct TourSeedSheet: View {
    var seed: Seed
    /// The home indicator's room. The sheet runs to the physical bottom edge,
    /// so it has to carry that inset itself.
    var safeBottom: CGFloat = 0
    var onCollect: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(.white.opacity(0.3))
                .frame(width: 36, height: 5)
                .padding(.top, 8)

            VStack(spacing: 16) {
                artwork
                SeedIdentityView(seed: seed)
                stats
                if let message = seed.message { bubble(message) }
                collect
            }
            .padding(.horizontal, Meadow.margin)
            .padding(.top, 14)
            .padding(.bottom, 16 + safeBottom)
        }
        .frame(maxWidth: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                .fill(Meadow.surface))
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        }
    }

    /// The play button is here because the real sheet has one and its absence
    /// is the first thing you notice. It takes no touches: the tour has no
    /// audio, and a control that answers nothing is worse than a picture of one.
    private var artwork: some View {
        ZStack(alignment: .bottomTrailing) {
            ArtworkView(url: seed.track.artworkURL, size: 124, cornerRadius: 20)
                .shadow(color: .black.opacity(0.35), radius: 14, y: 8)

            Image(systemName: "play.fill")
                .font(.title3)
                .foregroundStyle(Meadow.onAccent)
                .frame(width: 44, height: 44)
                .background(Meadow.accent, in: Circle())
                .offset(x: 10, y: 10)
        }
        .allowsHitTesting(false)
    }

    private var stats: some View {
        HStack(spacing: 10) {
            StatChip(symbol: "basket.fill", value: "\(seed.pickUpCount)", label: "pickups")
            StatChip(symbol: "heart.fill", value: "\(seed.likeCount)", label: "likes")
            StatChip(symbol: "hourglass", value: seed.timeRemaining.expiryCompact, label: "left")
            StatChip(symbol: "figure.walk", value: "18 m", label: "away")
        }
    }

    private func bubble(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "quote.opening")
                .font(.caption)
                .foregroundStyle(Meadow.accent)
            Text(message)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var collect: some View {
        Button(action: onCollect) {
            HStack(spacing: 8) {
                Image(systemName: "basket.fill")
                Text("Collect Seed")
            }
            .font(.headline)
            .foregroundStyle(Meadow.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Meadow.accent, in: Meadow.buttonShape)
        }
        .buttonStyle(.pressable)
    }
}
