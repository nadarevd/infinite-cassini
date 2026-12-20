import CoreGraphics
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
        /// A track is playing and nothing has been asked about it. Drawn by the
        /// tab bar's accessory (`NowPlayingAccessory`), not by the overlay.
        case pill
        /// A seed is open: art, title, and the four numbers that decide whether
        /// it is worth walking to.
        case card
        /// The whole screen: the note, who planted it, and the conversation.
        case page

        static func < (lhs: Detent, rhs: Detent) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// One size the player can rest at, and its height there.
    struct Stop: Equatable {
        var detent: Detent
        var height: CGFloat
    }

    /// Where a released drag lands. `stops` are the sizes there is something
    /// to show at, lowest first; `height` is the panel's live height and
    /// `velocity` the release speed, down positive.
    ///
    /// A flick goes one size in its direction; a slow release goes to the
    /// nearest size. Below the lowest stop is the way out: a flick down from
    /// it, or a drag 40pt past it, hides the player. Anything less springs
    /// back, so brushing the panel does not close it. Never past the pill:
    /// the music is stopped only from the pill itself.
    static func settle(from current: Detent, height: CGFloat, velocity: CGFloat,
                       stops: [Stop]) -> Detent {
        if let lowest = stops.first, lowest.detent > .pill, height < lowest.height - 40 { return .hidden }
        if velocity < -60 {
            return stops.first { $0.detent > current }?.detent ?? current
        }
        if velocity > 60 {
            return stops.last { $0.detent < current }?.detent ?? .hidden
        }
        return nearest(to: height, among: stops)
    }

    /// The stop whose height is closest to `height`; hidden when there are none.
    static func nearest(to height: CGFloat, among stops: [Stop]) -> Detent {
        stops.min { abs($0.height - height) < abs($1.height - height) }?.detent ?? .hidden
    }

    private(set) var detent: Detent = .hidden

    /// The live drag, in points, up positive. Its own object so that only the
    /// views that move with the finger read it: read in the player's body, it
    /// re-rendered the whole player on every frame of a drag.
    let drag = PlayerDrag()

    /// Where the tab bar's accessory put the pill, in screen space, and
    /// whether it is the narrow inline slot. The card grows out of it.
    struct AccessorySlot: Equatable {
        var frame: CGRect
        var isInline: Bool
    }
    var accessory: AccessorySlot?

    /// The card's measured height: Figma's 186 until larger text needs more.
    var cardHeight: CGFloat = PlayerTravel.cardHeight

    /// The colours of the cover on show. Here rather than in either view: the
    /// system rebuilds the accessory's content when it is touched, and a copy
    /// held there restarted from the fallback green every time.
    var palette = ArtworkPalette.fallback

    /// The Music app song being planted from the pill or the plant card.
    /// Presented by the overlay: the accessory cannot present (see
    /// `NowPlayingAccessory`).
    var planting: MusicTrack?

    /// Whether there is a page to grow to. False while the player shows a
    /// Music app song you have not planted: there is no seed, so no note,
    /// planter or conversation, and the card with its "Plant Seed" button is
    /// all there is. Planting it makes a seed, and this turns back on.
    var allowsPage = true {
        didSet { if !allowsPage, detent > .card { detent = .card } }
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
    /// post, so the seed always arrives in the same place. Never a mystery:
    /// a seed without its song has nothing to play, and its card is
    /// `MysterySeedCard`.
    func open(_ seed: Seed) {
        guard !seed.isTrackWithheld else { return }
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
        self.detent = allowsPage ? detent : min(detent, .card)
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

    /// The Music app moved on to another song while the card described the
    /// last one. Lets that one go but stays open: back and next on the card
    /// are pressed to keep looking, so the card re-picks the new song's seed
    /// or plant card. The page drops to the card, since its thread was the
    /// old seed's. The caller closes to the pill if nothing is describable.
    func songChanged() {
        seed = nil
        repeatSong = nil
        if detent > .card { detent = .card }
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

/// See `SeedPlayer.drag`.
@MainActor
@Observable
final class PlayerDrag {
    var offset: CGFloat = 0
    /// The finger on the card is scrubbing the Music app's song, decided at
    /// its first 8pt (`PlayerScrubber`). The card's own drag ignores it
    /// meanwhile: one finger either scrubs or moves the card, never both.
    /// Read only inside gesture callbacks, so not observed.
    @ObservationIgnored var isScrubbing = false
}
