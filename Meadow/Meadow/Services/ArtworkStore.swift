import UIKit
import ImageIO

/// Decoded artwork, fetched once and kept.
///
/// `AsyncImage` has no cache. Every instance that appears starts its own
/// request and its own full-size decode, and throws both away when it scrolls
/// off. On a detail screen that is invisible; in a feed it means the same
/// covers are re-fetched and re-decoded on every pass, which is the difference
/// between a list that glides and one that hitches.
///
/// Three things this does that `AsyncImage` does not:
///
/// - **Coalesces.** Twenty rows showing one cover make one request, not twenty.
/// - **Downsamples on decode.** A 3000px cover drawn at 52pt is 156px of pixels
///   and ~36MB of decoded bitmap; asking ImageIO for the thumbnail costs a
///   fraction of both, and decode — not download — is what drops frames.
/// - **Bounds itself.** `NSCache` evicts under memory pressure on its own, so a
///   long scroll cannot grow without limit.
actor ArtworkStore {
    static let shared = ArtworkStore()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 400
        // Roughly 64MB of decoded pixels. NSCache sheds this automatically
        // when the system asks, so the ceiling is a hint, not a leak.
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    /// Already-decoded artwork, if it happens to be here.
    ///
    /// Synchronous and nonisolated so a view can paint a cached cover on its
    /// very first frame instead of flashing a placeholder and settling — the
    /// single most visible cache tell.
    nonisolated func cached(_ url: URL, maxPixel: CGFloat) -> UIImage? {
        Self.sharedMemory.object(forKey: Self.key(url, maxPixel) as NSString)
    }

    func image(for url: URL, maxPixel: CGFloat) async -> UIImage? {
        let key = Self.key(url, maxPixel)
        if let hit = memory.object(forKey: key as NSString) { return hit }
        if let running = inFlight[key] { return await running.value }

        let task = Task<UIImage?, Never> { [maxPixel] in
            let data: Data?
            if url.isFileURL {
                data = try? Data(contentsOf: url, options: .mappedIfSafe)
            } else {
                data = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15)).0
            }
            guard let data else { return nil }
            return await Task.detached(priority: .utility) {
                Self.decode(data, maxPixel: maxPixel)
            }.value
        }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil

        if let image {
            let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
            memory.setObject(image, forKey: key as NSString, cost: cost)
            Self.sharedMemory.setObject(image, forKey: key as NSString, cost: cost)
        }
        return image
    }

    /// Mirror used by the nonisolated fast path. Same objects, so a hit here is
    /// a hit there. `NSCache` is thread-safe, which is what makes the
    /// `unsafe` opt-out sound.
    private nonisolated(unsafe) static let sharedMemory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 400
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    /// Size is part of the key: the same cover at 52pt and at 150pt are
    /// different bitmaps, and sharing one would either blur the large use or
    /// waste memory on the small one.
    private nonisolated static func key(_ url: URL, _ maxPixel: CGFloat) -> String {
        "\(url.absoluteString)|\(Int(maxPixel.rounded()))"
    }

    private nonisolated static func decode(_ data: Data, maxPixel: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData,
            [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(64, Int(maxPixel.rounded())),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: image)
    }
}
