import SwiftUI
import UIKit

/// The player's cover: the pill's, the card's and the page's.
///
/// `ArtworkView` swaps to its placeholder the moment its URL changes, and the
/// Music app's next song usually arrives with no artwork URL at all (the
/// catalogue lookup fills it in a second later), so every song change flashed
/// a grey note between two covers. This keeps the last cover up until the new
/// one is decoded, then slides it in from the side the song came from: from
/// the right after next, from the left after back, a crossfade when nobody
/// here pressed anything or Reduce Motion is on.
///
/// The placeholder is for the very first song with no cover yet, and for a
/// song that turns out to have none. Its own type rather than an option on
/// `ArtworkView`, which the map's markers and every list share.
struct SongArtwork: View {
    var track: MusicTrack?
    var size: CGFloat
    var cornerRadius: CGFloat

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var swap: ArtworkSwap
    @State private var incoming: Face
    @State private var outgoing: Face = .fallback
    @State private var slide: ArtworkSlide = .crossfade
    /// Bumped on every swap; replays the slide.
    @State private var swaps = 0

    /// What one side of the slide shows.
    enum Face {
        case fallback
        case image(UIImage)

        var isImage: Bool { if case .image = self { true } else { false } }
    }

    init(track: MusicTrack?, size: CGFloat, cornerRadius: CGFloat) {
        self.track = track
        self.size = size
        self.cornerRadius = cornerRadius
        // A cover already decoded paints on the first frame, as `ArtworkView`
        // does: starting on the placeholder would slide in a cover we had.
        let request = ArtworkSwap.Request(key: track?.id, url: track?.artworkURL)
        if let url = request.url,
           let hit = ArtworkStore.shared.cached(ArtworkView.sized(url, pixels: size * 3), maxPixel: size * 3) {
            _swap = State(initialValue: ArtworkSwap(showing: request))
            _incoming = State(initialValue: .image(hit))
        } else {
            _swap = State(initialValue: ArtworkSwap())
            _incoming = State(initialValue: .fallback)
        }
    }

    private var pixels: CGFloat { size * 3 }
    private var request: ArtworkSwap.Request { .init(key: track?.id, url: model.artworkURL(for: track)) }
    private var showsPlaceholder: Bool { swap.showsPlaceholder(pending: model.artworkPending(for: track)) }

    var body: some View {
        Color.clear
            .keyframeAnimator(initialValue: 0.0, trigger: swaps) { _, travel in
                faces(travel)
            } keyframes: { _ in
                // 1 is the start of a swap, 0 at rest; the animator returns
                // to 0 when it ends, which is the settled cover.
                KeyframeTrack {
                    MoveKeyframe(1.0)
                    CubicKeyframe(0.0, duration: slide == .crossfade ? 0.25 : 0.36)
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .task(id: request) { await load(request) }
            .onChange(of: showsPlaceholder) { _, shows in
                if shows { present(.fallback) }
            }
    }

    /// The two covers at `travel` (1 just swapped, 0 settled).
    @ViewBuilder
    private func faces(_ travel: Double) -> some View {
        ZStack {
            if travel > 0 {
                face(outgoing)
                    .offset(x: slide.outgoingOffset(size: size, travel: travel))
            }
            face(incoming)
                .offset(x: slide.incomingOffset(size: size, travel: travel))
                .opacity(slide == .crossfade ? 1 - travel : 1)
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder
    private func face(_ face: Face) -> some View {
        switch face {
        case .image(let image):
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: size, height: size)
                .clipped()
        case .fallback:
            ZStack {
                Theme.artworkFallback
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.white.opacity(0.7))
            }
            .frame(width: size, height: size)
        }
    }

    private func load(_ request: ArtworkSwap.Request) async {
        guard let url = swap.want(request) else { return }
        // A preview's or a seed's cover is known up front and only has to
        // download; holding the last song's cover under the new title for as
        // long as that takes (up to a 15 s timeout) read as the wrong cover.
        // The Music app's song holds for its lookup instead (`artworkPending`).
        let hold: Task<Void, Never>? = model.isAppleMusic(track) ? nil : Task {
            try? await Task.sleep(for: ArtworkSwap.holdLimit)
            guard !Task.isCancelled, swap.target == request, swap.shown?.key != request.key else { return }
            present(.fallback)
        }
        defer { hold?.cancel() }
        let sized = ArtworkView.sized(url, pixels: pixels)
        let image: UIImage?
        if ItemArtworkImages.isHandle(url) {
            // The Music app's own cover, straight from memory: nil when the
            // handle is no longer the held read, so never another song's.
            image = ItemArtworkImages.shared.image(for: url)
        } else if let hit = ArtworkStore.shared.cached(sized, maxPixel: pixels) {
            image = hit
        } else {
            image = await ArtworkStore.shared.image(for: sized, maxPixel: pixels)
        }
        // A newer song cancelled this load; its own load decides what shows.
        guard !Task.isCancelled else { return }
        guard let image else { swap.failed(request); return }
        // Belt and braces with the cancel: only the newest request lands.
        guard swap.loaded(request) else { return }
        present(.image(image))
    }

    private func present(_ face: Face) {
        // Whatever was shown is gone from the screen once the placeholder
        // is up, so its cover must load again if its song comes back.
        if !face.isImage { swap.placeholderShown() }
        if !face.isImage, !incoming.isImage { return }
        slide = ArtworkSlide(direction: model.artworkDirection(for: track),
                             reduceMotion: reduceMotion, hadPrevious: incoming.isImage && face.isImage)
        outgoing = incoming
        incoming = face
        swaps += 1
    }
}

/// Which cover the player may show, as songs change faster than covers load.
///
/// Pure, so `PlayerTransportTests` can play out the races: a cover arriving for
/// a song that is no longer playing must never replace the newer one, and the
/// last cover stands in only while the new song's may still come.
struct ArtworkSwap: Equatable {
    /// A song (its track id) and the cover URL it has so far, if any.
    struct Request: Hashable {
        var key: String?
        var url: URL?
    }

    /// The song whose cover is on screen, nil while the placeholder is.
    private(set) var shown: Request?
    /// The song that is playing now.
    private(set) var target: Request?

    init(showing shown: Request? = nil) {
        self.shown = shown
        self.target = shown
    }

    /// The player moved on to `request`. Returns the cover to load, or nil
    /// when there is none yet or it is already the one up (the next track
    /// on the same album).
    mutating func want(_ request: Request) -> URL? {
        target = request
        guard let url = request.url else { return nil }
        if url == shown?.url {
            shown = request
            return nil
        }
        return url
    }

    /// A cover finished decoding. True when it may go on screen, which is
    /// only when it is still the newest song's.
    mutating func loaded(_ request: Request) -> Bool {
        guard request == target, request.url != nil else { return false }
        shown = request
        return true
    }

    /// How long a preview's or seed's new cover may take before the last
    /// one gives way to the placeholder.
    static let holdLimit: Duration = .seconds(1)

    /// The placeholder went on screen: nothing is shown any more, so a song
    /// whose cover was up before loads it again (A, a coverless B, A).
    mutating func placeholderShown() {
        shown = nil
    }

    /// A cover failed to load. If it was the newest song's, an older cover
    /// would be the wrong song's, so the placeholder takes over.
    mutating func failed(_ request: Request) {
        if request == target { shown = nil }
    }

    /// Whether the placeholder should show: nothing has been shown yet, or a
    /// new song with no cover URL is playing and none is on its way.
    func showsPlaceholder(pending: Bool) -> Bool {
        guard let shown else { return true }
        guard let target, target.key != shown.key, target.url == nil else { return false }
        return !pending
    }
}

/// How a new cover comes in.
enum ArtworkSlide: Equatable {
    /// From the right: next.
    case fromTrailing
    /// From the left: back.
    case fromLeading
    case crossfade

    /// A slide needs a direction someone chose and a cover to push out; the
    /// first cover, a change from elsewhere and Reduce Motion fade instead.
    init(direction: SkipDirection?, reduceMotion: Bool, hadPrevious: Bool) {
        guard !reduceMotion, hadPrevious, let direction else {
            self = .crossfade
            return
        }
        self = direction == .forward ? .fromTrailing : .fromLeading
    }

    /// Where the new cover sits at `travel` (1 at the start, 0 at rest).
    func incomingOffset(size: CGFloat, travel: Double) -> CGFloat {
        switch self {
        case .fromTrailing: size * travel
        case .fromLeading: -size * travel
        case .crossfade: 0
        }
    }

    /// Where the old cover sits: centred at the start, pushed out by the end.
    func outgoingOffset(size: CGFloat, travel: Double) -> CGFloat {
        switch self {
        case .fromTrailing: -size * (1 - travel)
        case .fromLeading: size * (1 - travel)
        case .crossfade: 0
        }
    }
}
