import Foundation

/// The song somebody has on repeat, as the player opens it.
///
/// Treated like a seed on screen (the same card, the same full panel, its own
/// conversation) but it is not one. It has no place and no expiry, so there
/// is nothing to walk to, nothing to collect and no time left to show; it is
/// simply what this person is listening to.
///
/// Its thread is keyed on the owner *and* the song, so changing your song
/// starts a fresh conversation rather than filing last month's comments under
/// this month's music (024_repeat_song_comments.sql).
struct RepeatSong: Identifiable, Hashable {
    var owner: UserProfile
    var track: MusicTrack

    /// One thread per person per song.
    var id: String { "\(owner.id.uuidString):\(track.id)" }

    /// The profile's song, if it has one.
    init?(owner: UserProfile) {
        guard let track = owner.favoriteTrack else { return nil }
        self.init(owner: owner, track: track)
    }

    init(owner: UserProfile, track: MusicTrack) {
        self.owner = owner
        self.track = track
    }
}
