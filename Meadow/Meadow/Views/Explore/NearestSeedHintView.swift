import SwiftUI

/// What the map says when nothing is in range: how far the closest seed is,
/// which way, and the one thing you can do right here, which is plant.
///
/// An empty map used to say nothing, which reads as broken. Apple Maps and
/// Find My answer "nothing here" with distance and direction; this does the
/// same with the coarse answer `nearest_seed` gives (021).
struct NearestSeedHintView: View {
    var hint: NearestSeedHint
    /// The map's rotation, so the arrow points where the seed is on screen,
    /// not where north would be.
    var mapHeading: Double

    @Environment(\.startPlanting) private var startPlanting

    var body: some View {
        switch hint {
        case .unknown:
            EmptyView()
        case .nothingNearby:
            panel(icon: Image(systemName: "leaf"), headline: "No seeds nearby yet", direction: nil)
        case .seed(let nearest):
            panel(icon: Image(systemName: "location.north.fill")
                        .rotationEffect(.degrees(nearest.bearing.degrees - mapHeading)),
                  headline: nearest.headline,
                  direction: nearest.directionText)
        }
    }

    private func panel<Icon: View>(icon: Icon, headline: String, direction: String?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            icon
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(headline)
                        .font(.subheadline.weight(.semibold))
                    if let direction {
                        Text(direction)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                Button("Be the First to Plant Here") { startPlanting() }
                    .buttonStyle(.glassProminent)
                    .controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .accessibilityIdentifier("explore.nearestSeed")
    }
}

#Preview {
    VStack(spacing: 12) {
        NearestSeedHintView(hint: .seed(NearestSeed(distanceMeters: 2_400, bearing: .northEast)), mapHeading: 0)
        NearestSeedHintView(hint: .nothingNearby, mapHeading: 0)
    }
    .padding()
}
