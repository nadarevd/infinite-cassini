import Foundation
import Observation

/// The one container above the tab bar.
///
/// It used to be two things pretending to be separate: a now-playing bar that
/// could only play, and a modal sheet that could only inform. Tapping the bar
/// opened the sheet, which covered the map you were standing on — so the app
/// had two ways to talk about the same seed and neither could do both jobs.
///
/// This is the state behind one container that grows instead. Nothing presents
/// a sheet; everything hands a seed to the player and lets it open.
@MainActor
@Observable
final class SeedPlayer {

    /// How much of itself the player is showing.
    enum Detent: Int, Comparable, CaseIterable {
        /// Not on screen at all.
        case hidden
        /// A track is playing and nothing has been asked about it.
        case pill
        /// A seed is open: art, title, and the four numbers that decide whether
        /// it is worth walking to.
        case card
        /// Everything else — the note, who planted it, and the conversation.
        case full
        /// The same panel grown to the whole screen, over the tab bar: more of
        /// the conversation, and room to write in it.
        case expanded

        static func < (lhs: Detent, rhs: Detent) -> Bool { lhs.rawValue < rhs.rawValue }

        /// Resting height, before the drag offset. `full` and `expanded` are
        /// resolved against the screen by the view, the only thing that knows it.
        var height: CGFloat? {
            switch self {
            case .hidden: return 0
            case .pill:   return 50
            case .card:   return 186
            case .full, .expanded: return nil
            }
        }
    }

    private(set) var detent: Detent = .hidden

    /// Whether there is a third size to grow to. False while the pill shows a
    /// Music app song you have not planted: there is no seed, so no note,
    /// planter or conversation, and the card with its "Plant Seed" button is
    /// all there is. Planting it makes a seed, and this turns back on.
    var allowsFull = true {
        didSet { if !allowsFull, detent > .card { detent = .card } }
    }

    /// Room the player is currently occupying, for anything else pinned to the
    /// bottom of the screen. Otherwise the map's own controls end up buried
    /// under it — which looked like a rendering bug rather than a layering one.
    var clearance: CGFloat {
        switch detent {
        case .hidden: return 0
        case .pill:   return 50 + 12
        case .card:   return 186 + 12
        // The larger sizes cover them regardless; no point pushing further.
        case .full, .expanded: return 186 + 12
        }
    }

    /// The seed the player is describing. Nil while it is only playing music —
    /// a track auditioned from search has no seed behind it.
    private(set) var seed: Seed?

    /// The profile song the player is describing instead of a seed. Never set
    /// alongside `seed`: the panel describes one thing at a time.
    private(set) var repeatSong: RepeatSong?

    /// Whether the player is describing anything, a seed or a profile song.
    var isDescribing: Bool { seed != nil || repeatSong != nil }

    /// Opens a seed. The same call from the map, the garden, a profile or a
    /// post, so the seed always arrives in the same place.
    func open(_ seed: Seed) {
        self.seed = seed
        repeatSong = nil
        if detent < .card { detent = .card }
    }

    /// Opens the song somebody has on repeat, in the same card a seed opens in.
    func open(_ repeatSong: RepeatSong) {
        self.repeatSong = repeatSong
        seed = nil
        if detent < .card { detent = .card }
    }

    /// A track started with no seed behind it — search, or a preview from a row
    /// that is not a planting.
    func showPill() {
        guard detent == .hidden else { return }
        detent = .pill
    }

    func set(_ detent: Detent) {
        self.detent = allowsFull ? detent : min(detent, .card)
        if detent == .hidden { seed = nil; repeatSong = nil }
    }

    /// Tapping the collapsed pill. If there is a seed behind the music it
    /// opens; if there is not, there is nothing to open and it stays put.
    func tapped() {
        guard detent == .pill else { return }
        if isDescribing { detent = .card }
    }

    /// Leaving the screen the player was opened over (a tab switch). Shrinks
    /// back to the pill but keeps the seed, so tapping the pill reopens it,
    /// and never touches playback. Hidden and pill are left alone.
    func collapseToPill() {
        guard detent > .pill else { return }
        detent = .pill
    }

    /// The pill always means the song that is playing. When it holds a seed
    /// or repeat song that is not that song (a new preview started, or a seed
    /// opened over the music was dismissed back to the pill), that one is let
    /// go, so expanding opens what is actually playing. Nothing playing leaves
    /// it alone. Only at the pill: an open card is the thing being looked at,
    /// whatever plays underneath it.
    func playbackChanged(to track: MusicTrack?) {
        guard detent == .pill, let track else { return }
        if let seed, seed.track.id != track.id { self.seed = nil }
        if let repeatSong, repeatSong.track.id != track.id { self.repeatSong = nil }
    }

    /// The seed is gone, but the music may not be.
    func closeSeed(isPlaying: Bool) {
        seed = nil
        repeatSong = nil
        detent = isPlaying ? .pill : .hidden
    }

    func dismiss() {
        seed = nil
        repeatSong = nil
        detent = .hidden
    }

    /// Keeps an open seed in step with a like or a collect made elsewhere.
    func update(_ transform: (inout Seed) -> Void) {
        guard var current = seed else { return }
        transform(&current)
        seed = current
    }
}
