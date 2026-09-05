import SwiftUI

/// The garden tab as the tour shows it — the payoff it is selling.
///
/// Drawn at the app's own scale rather than as a miniature: the tour fills the
/// screen, so anything sized for a mock inside a phone picture reads as a
/// screenshot of a screenshot. The list carries no header of its own; the tour's
/// headline above it already says what this is.
struct TourGardenView: View {
    /// Room to leave at the top and bottom for the tour's own copy and controls.
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0

    private let seeds = TourFixtures.collected

    var body: some View {
        VStack(spacing: 0) {
            filter
                .padding(.horizontal, 20)
                // Clear of the tour's headline, which sits directly above.
                .padding(.top, 22)
                .padding(.bottom, 16)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(seeds.enumerated()), id: \.offset) { index, seed in
                        row(seed)
                        if index < seeds.count - 1 { divider }
                    }
                }
                .padding(.horizontal, 20)
            }
            // Presentational: the tour drives itself, and a list that scrolled
            // under the finger would fight the swipe between steps.
            .scrollDisabled(true)
            .mask(fade)
        }
        .padding(.top, topInset)
        .padding(.bottom, bottomInset)
        .background(Meadow.paper)
    }

    private var filter: some View {
        HStack(spacing: 0) {
            segment("Planted", selected: false)
            segment("Collected", selected: true)
        }
        .background(Color.white.opacity(0.08), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func segment(_ title: String, selected: Bool) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(selected ? .black : .white.opacity(0.6))
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.clear), in: Capsule())
    }

    private var divider: some View {
        Rectangle()
            .fill(.white.opacity(0.07))
            .frame(height: 1)
            .padding(.leading, 64)
    }

    /// The list runs off the bottom rather than stopping short, so it reads as
    /// a garden that keeps going.
    private var fade: some View {
        LinearGradient(stops: [.init(color: .black, location: 0),
                               .init(color: .black, location: 0.86),
                               .init(color: .clear, location: 1)],
                       startPoint: .top, endPoint: .bottom)
    }

    private func row(_ seed: Seed) -> some View {
        HStack(spacing: 12) {
            ArtworkView(url: seed.track.artworkURL, size: 52, cornerRadius: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(seed.track.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(seed.track.artistName)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(Meadow.accent)
        }
        .padding(.vertical, 10)
    }
}
