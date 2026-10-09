import Foundation

/// How the Music app's song reaches Meadow's player. Replaces the old
/// "Show what I'm playing" switch: off is the switch off, and on now comes in
/// two strengths, because a pill that returns on every new song was too much
/// for some people and exactly right for others.
enum AppleMusicInPlayer: String, Codable, CaseIterable, Identifiable {
    case off
    /// The pill appears when Music goes from stopped to playing. Swiped away,
    /// it stays away until Music stops and starts again.
    case whenMusicStarts
    /// As above, and every new song brings a swiped-away pill back.
    case followEverySong

    var id: Self { self }

    /// What the option is called in Settings.
    var title: String {
        switch self {
        case .off: "Off"
        case .whenMusicStarts: "Show when Music starts"
        case .followEverySong: "Follow every new song"
        }
    }

    /// The option chosen when the feature is turned on without picking one,
    /// from the map's card or from Auto-plant.
    static let defaultOn: Self = .followEverySong

    /// How the Music app came to be playing.
    enum Start: Equatable {
        /// Stopped or paused, then playing.
        case fromStopped
        /// Another song while it was already playing.
        case newSong
    }

    /// Whether this start hands the pill to the Music app.
    func showsPill(on start: Start) -> Bool {
        switch self {
        case .off: false
        case .whenMusicStarts: start == .fromStopped
        case .followEverySong: true
        }
    }

    /// The setting as saved before this enum: the old switch on means the
    /// behaviour it always had, which is following every song.
    init(legacyShowsAppleMusic: Bool) {
        self = legacyShowsAppleMusic ? .followEverySong : .off
    }
}
