import SwiftUI

/// What the confirm step shows once the week's seeds are all planted.
///
/// Takes over the whole step: no note field and no plant button, because
/// neither can do anything until Monday. The chosen song floats over the
/// meadow, the seed that is waiting, and the sprouts below are the allowance,
/// all of it in the ground. One line says when more arrive.
struct OutOfSeedsView: View {
    var track: MusicTrack
    var weeklyLimit: Int
    /// An optional way forward, such as the Meadow+ upsell. Nil in the beta.
    var action: Action?

    struct Action {
        var title: String
        var perform: () -> Void
    }

    /// Where the meadow starts below the top of the hero, leaving the cover
    /// its sky.
    private static let sceneInset: CGFloat = 56

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                MeadowSceneView(seedCount: weeklyLimit, plantedCount: weeklyLimit)
                    .padding(.top, Self.sceneInset)
                song.padding(.top, 12)
            }

            VStack(spacing: 6) {
                Text("You’re out of seeds to plant!")
                    .font(.system(size: 24, weight: .bold))
                    .tracking(-0.3)
                Text("New ones arrive every Monday.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.top, 4)

            if let action {
                Button(action.title, action: action.perform)
                    .font(.headline)
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .padding(.top, 28)
            }
        }
        .padding(.bottom, 32)
    }

    private var song: some View {
        VStack(spacing: 12) {
            ArtworkView(url: track.artworkURL, size: 104, cornerRadius: 18)
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.4), radius: 12, y: 12)

            VStack(spacing: 1) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                Text(track.artistName)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .padding(.horizontal, 40)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(track.title) by \(track.artistName), waiting for a seed")
    }
}
