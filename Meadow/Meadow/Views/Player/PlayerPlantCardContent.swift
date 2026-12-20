import SwiftUI

/// The card for a Music app song you have not planted.
///
/// The same track row and progress bar as `PlayerCardContent`, so the two read
/// as one card, but the stat row gives way to the one thing there is to do:
/// there is no seed yet, so there are no pickups, likes or distance to count.
///
/// Equatable on the track alone, for the same reason as `PlayerCardContent`.
struct PlayerPlantCardContent: View, Equatable {
    var track: MusicTrack
    var plant: () -> Void
    /// The Music app has moved on and this is still the last song's track,
    /// for the moment until the new one is named: planting would plant the
    /// wrong song, so the button waits.
    var isStale = false
    /// Which half to draw; see `PlayerCardPart`.
    var part: PlayerCardPart = .all

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.track == rhs.track && lhs.isStale == rhs.isStale && lhs.part == rhs.part
    }

    /// A library-only song has no catalogue id, and a seed is a catalogue id
    /// somewhere on the map, so there would be nothing for anyone to play.
    private var isPlantable: Bool { track.provider != .appleMusic }

    var body: some View {
        VStack(spacing: 9) {
            if part != .actions {
                PlayerTrackRow(track: track)
                    .padding(.trailing, 10)

                LivePlaybackProgressBar(track: track)
                    .padding(.horizontal, 4)
                    .padding(.top, 7)
            }

            if part != .media { plantButton }
        }
        .padding(.horizontal, 20)
    }

    private var plantButton: some View {
        Button(action: plant) {
            Label(isPlantable ? "Plant This Song" : "Only store songs can be planted",
                  systemImage: "leaf.fill")
                .scaledFont(15, weight: .semibold)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(Theme.meadowGreen.opacity(isPlantable && !isStale ? 1 : 0.35), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .disabled(!isPlantable || isStale)
    }
}
