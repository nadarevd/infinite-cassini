import SwiftUI

/// The seed card in its mystery form (Figma `Meadow/Map Engagement` · 07b):
/// who planted it, how far and which way. No preview, no artwork, nothing
/// playable: the song is not on the phone to show.
struct MysterySeedCard: View {
    var seed: Seed
    /// False for a copy from the feed or a profile, whose spot is rounded to
    /// about a kilometre: "120 m north-east" would be made up.
    var hasExactSpot = true
    @Environment(AppModel.self) private var model
    @State private var planter: UserProfile?

    var body: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.l) {
            HStack(spacing: Meadow.Space.m) {
                MysteryFace()
                    .frame(width: 56, height: 56)
                    .clipShape(seed.planterMarkerShape == .circle
                               ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 12, style: .continuous)))
                VStack(alignment: .leading, spacing: Meadow.Space.xs) {
                    Text("Something's planted here")
                        .font(.headline)
                        .foregroundStyle(Meadow.ink)
                    Text(planterLine)
                        .font(.subheadline)
                        .foregroundStyle(Meadow.inkSecondary)
                        .lineLimit(1)
                }
            }
            if let whereabouts {
                Label(whereabouts, systemImage: "location.north.line")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.ink)
            }
            Text("Get closer to see what it is. Within \(Int(GameRules.revealRadius)) m it reveals, for good.")
                .font(.footnote)
                .foregroundStyle(Meadow.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Meadow.Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: seed.planterID) {
            guard let id = seed.planterID else { return }
            // Decoration: without it the card still says what matters.
            planter = try? await model.backend.profile(id)
        }
    }

    private var planterLine: String {
        if seed.planterIsCurator { return "Planted by Meadow" }
        if let deleted = seed.deletedAuthor { return "Planted by \(deleted.label)" }
        return planter.map { "Planted by \($0.displayName)" } ?? "Planted by someone nearby"
    }

    /// "120 m north-east", from where you stand now.
    private var whereabouts: String? {
        guard hasExactSpot, let here = model.location.currentCoordinate else { return nil }
        let bearing = CompassPoint(degrees: CompassPoint.azimuth(from: here, to: seed.coordinate))
        return "\(seed.distance(from: here).walkLabel) \(bearing.name)"
    }
}

/// A mystery seed to present, and whether its spot is exact.
struct MysteryOpening: Identifiable {
    var seed: Seed
    var hasExactSpot: Bool
    var id: UUID { seed.id }
}
