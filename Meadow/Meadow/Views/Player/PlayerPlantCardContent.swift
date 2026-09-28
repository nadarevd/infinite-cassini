import SwiftUI

/// The card for a Music app song you have not planted.
///
/// The same track row and progress bar as `PlayerCardContent`, so the two read
/// as one card, but the stat row gives way to the one thing there is to do:
/// there is no seed yet, so there are no pickups, likes or distance to count.
struct PlayerPlantCardContent: View {
    var track: MusicTrack
    var elapsed: TimeInterval
    var duration: TimeInterval
    var plant: () -> Void

    /// A library-only song has no catalogue id, and a seed is a catalogue id
    /// somewhere on the map, so there would be nothing for anyone to play.
    private var isPlantable: Bool { track.provider != .appleMusic }

    var body: some View {
        VStack(spacing: 9) {
            PlayerTrackRow(track: track)
                .padding(.trailing, 10)

            PlaybackProgressBar(elapsed: elapsed, duration: duration)
                .padding(.horizontal, 4)
                .padding(.top, 7)

            Button(action: plant) {
                Label(isPlantable ? "Plant Seed" : "Only store songs can be planted",
                      systemImage: "leaf.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(Theme.meadowGreen.opacity(isPlantable ? 1 : 0.35), in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(!isPlantable)
        }
        .padding(.horizontal, 20)
    }
}
