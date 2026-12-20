import SwiftUI
import UIKit

/// The few colours a song's cover is remembered by, ready to paint with.
///
/// This is what makes each seed feel like its own thing: the player sits on a
/// slow wash of the cover's colours rather than the same green for every song.
/// The colours are already pulled into the band white text reads well on (see
/// `PaletteExtractor`), so a caller can put type on top without checking.
struct ArtworkPalette: Equatable, Sendable {
    /// Four or five colours, strongest first.
    let colors: [Color]
    /// The strongest colour, a little darker. For edges and corners, where a
    /// deeper frame makes the lighter colours in the middle read as depth.
    let dominant: Color

    /// Meadow's own greens, for a seed with no artwork or one that failed to
    /// load. Several neighbouring greens rather than one, so the background
    /// still moves instead of sitting as a flat fill.
    static let fallback = ArtworkPalette(
        colors: [
            Theme.meadowGreen,
            Color(red: 0.16, green: 0.45, blue: 0.30),
            Color(red: 0.18, green: 0.58, blue: 0.52),
            Color(red: 0.42, green: 0.70, blue: 0.36),
            Theme.deepGreen,
        ],
        dominant: Color(red: 0.08, green: 0.22, blue: 0.16))

    init(colors: [Color], dominant: Color) {
        self.colors = colors
        self.dominant = dominant
    }

    /// Built from `PaletteExtractor` output. Nil when there was nothing to
    /// build from, so the caller falls back rather than painting nothing.
    init?(extracted: [OKLab]) {
        guard let strongest = extracted.first else { return nil }
        self.colors = extracted.map(Self.color)
        self.dominant = Self.color(PaletteExtractor.darkened(strongest))
    }

    private static func color(_ lab: OKLab) -> Color {
        let rgb = PaletteExtractor.sRGB(lab)
        return Color(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
    }
}

/// Palettes, worked out once per cover and kept.
///
/// Extraction is cheap but not free (a decode, a redraw and a k-means pass),
/// and the player asks for the same cover every time it opens. Same shape as
/// `ArtworkStore`: concurrent asks for one cover share one extraction, and the
/// results live in an `NSCache` so memory pressure can take them back.
actor ArtworkPaletteStore {
    static let shared = ArtworkPaletteStore()

    /// 64px is the smallest thumbnail `ArtworkStore` decodes, and already twice
    /// what the extractor samples. Size is part of `ArtworkStore`'s key, so
    /// every palette asks for the same one and a cover is decoded for this once.
    private static let thumbnailPixels: CGFloat = 64

    private var inFlight: [URL: Task<ArtworkPalette?, Never>] = [:]

    /// A palette already worked out for `url`, if there is one.
    ///
    /// Synchronous and nonisolated so the player can paint the right colours on
    /// its first frame when a seed is reopened, instead of flashing green and
    /// fading across. Nil `url` has a known answer, so it is never a miss.
    nonisolated func cached(_ url: URL?) -> ArtworkPalette? {
        guard let url else { return .fallback }
        return Self.memory.object(forKey: url as NSURL)?.palette
    }

    /// The palette for `url`. Never fails: no artwork, a failed download and
    /// an all-transparent image all come back as `.fallback`.
    func palette(for url: URL?) async -> ArtworkPalette {
        guard let url else { return .fallback }
        if let hit = cached(url) { return hit }
        if let running = inFlight[url] { return await running.value ?? .fallback }

        // Nil means "could not look", not "no colours": a failed download is
        // not cached, so the next open tries again instead of staying green.
        let task = Task<ArtworkPalette?, Never> {
            // The Music app's own cover comes from memory, the same image the
            // cover shows, so the tint is always that cover's.
            let image = ItemArtworkImages.isHandle(url)
                ? ItemArtworkImages.shared.image(for: url)
                : await ArtworkStore.shared.image(for: url, maxPixel: Self.thumbnailPixels)
            guard let image,
                  let cgImage = image.cgImage
            else { return nil }
            return await Task.detached(priority: .utility) {
                ArtworkPalette(extracted: PaletteExtractor.extract(from: cgImage)) ?? .fallback
            }.value
        }
        inFlight[url] = task
        let result = await task.value
        inFlight[url] = nil

        guard let palette = result else { return .fallback }
        Self.memory.setObject(Box(palette), forKey: url as NSURL)
        return palette
    }

    /// A handful of colours per cover, so the limit is about how many covers,
    /// not bytes. 200 is far more than one session plays.
    ///
    /// `unsafe` only because `NSCache` is not marked `Sendable`; it is
    /// documented thread-safe, which is what lets `cached` read it from any
    /// thread without going through the actor.
    private nonisolated(unsafe) static let memory: NSCache<NSURL, Box> = {
        let cache = NSCache<NSURL, Box>()
        cache.countLimit = 200
        return cache
    }()

    /// `NSCache` holds objects, and a palette is a struct.
    private final class Box: Sendable {
        let palette: ArtworkPalette
        init(_ palette: ArtworkPalette) { self.palette = palette }
    }
}
