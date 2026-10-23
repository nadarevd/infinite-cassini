import Foundation
import UIKit

/// Which profile slot a picked photo fills. Each carries its own downscale
/// target — avatars render at 84pt, banners at full screen width.
enum ProfileMediaKind: String, Sendable {
    case avatar, banner
    /// Attached to a post. Wider than a banner because a feed photo is the
    /// content, not a backdrop, and people pinch into them.
    case post

    var maxDimension: CGFloat {
        switch self {
        case .avatar: return 512
        case .banner: return 1600
        case .post:   return 2048
        }
    }
}

/// Where profile photos live. `LocalProfileMediaStore` keeps them inside the
/// app container (mock mode); a Supabase Storage adapter drops in behind the
/// same protocol when the real backend goes live. Callers only ever see a URL.
protocol ProfileMediaStore: Sendable {
    func store(_ imageData: Data, kind: ProfileMediaKind, for userID: UUID) async throws -> URL
    /// Uploads an already-encoded movie from disk. Separate from `store`
    /// because that one re-encodes its input as a downscaled JPEG, which is
    /// exactly the wrong thing to do to an mp4. Takes a file rather than
    /// `Data` so tens of megabytes never sit in memory, and reports progress
    /// from 0 to 1 so the composer can draw a real bar.
    func storeVideo(fileAt fileURL: URL,
                    for userID: UUID,
                    progress: @escaping @Sendable (Double) -> Void) async throws -> URL
    func remove(_ url: URL) async
}

/// On-device store: downscales to JPEG and writes into Application Support.
struct LocalProfileMediaStore: ProfileMediaStore {

    func store(_ imageData: Data, kind: ProfileMediaKind, for userID: UUID) async throws -> URL {
        let maxDimension = kind.maxDimension
        let jpeg = try await Task.detached(priority: .userInitiated) {
            try ProfileMediaFiles.downscaledJPEG(imageData, maxDimension: maxDimension)
        }.value

        let directory = try ProfileMediaFiles.directory()
        let name = "\(userID.uuidString)-\(kind.rawValue)-\(UUID().uuidString).jpg"
        let url = directory.appendingPathComponent(name)
        try jpeg.write(to: url, options: .atomic)
        return url
    }

    func storeVideo(fileAt fileURL: URL,
                    for userID: UUID,
                    progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let directory = try ProfileMediaFiles.directory()
        let url = directory.appendingPathComponent("\(userID.uuidString)-post-\(UUID().uuidString).mp4")
        try FileManager.default.copyItem(at: fileURL, to: url)
        progress(1)
        return url
    }

    func remove(_ url: URL) async {
        guard url.isFileURL, let resolved = ProfileMediaFiles.resolve(url) else { return }
        try? FileManager.default.removeItem(at: resolved)
    }
}

enum ProfileMediaError: LocalizedError {
    case unreadableImage

    var errorDescription: String? {
        "That photo couldn't be read. Try a different one."
    }
}

/// File plumbing shared by the store and every view that renders its URLs.
enum ProfileMediaFiles {

    static func directory() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
                                               in: .userDomainMask,
                                               appropriateFor: nil,
                                               create: true)
        let directory = base.appending(path: "ProfileMedia", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// iOS hands the app a fresh container path on every reinstall, so a file
    /// URL persisted inside a profile goes stale. Remote URLs pass through
    /// untouched; local ones are re-anchored to today's container by filename,
    /// and resolve to nil once the file is actually gone.
    static func resolve(_ url: URL?) -> URL? {
        guard let url else { return nil }
        guard url.isFileURL else { return url }
        guard let directory = try? directory() else { return nil }
        let current = directory.appending(path: url.lastPathComponent)
        return FileManager.default.fileExists(atPath: current.path) ? current : nil
    }

    /// Photo-library originals run to tens of megabytes; profiles don't need
    /// more than a screen's worth of pixels.
    static func downscaledJPEG(_ data: Data, maxDimension: CGFloat) throws -> Data {
        guard let image = UIImage(data: data) else { throw ProfileMediaError.unreadableImage }

        let longestEdge = max(image.size.width, image.size.height)
        let scale = longestEdge > maxDimension ? maxDimension / longestEdge : 1
        let size = CGSize(width: (image.size.width * scale).rounded(),
                          height: (image.size.height * scale).rounded())

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }

        guard let jpeg = resized.strippedJPEG(quality: 0.85) else {
            throw ProfileMediaError.unreadableImage
        }
        return jpeg
    }
}

/// Uploads profile photos to the server so they resolve on every device.
/// Swap `AppModel.media` to this once `APIConfig` is filled in.
struct RemoteProfileMediaStore: ProfileMediaStore {
    /// Not Sendable-captured: the client is main-actor bound, so it's fetched
    /// through a main-actor accessor at call time.
    let upload: @Sendable @MainActor (Data, ProfileMediaKind) async throws -> URL
    let uploadVideo: @Sendable @MainActor (URL, @escaping @Sendable (Double) -> Void) async throws -> URL

    func store(_ imageData: Data, kind: ProfileMediaKind, for userID: UUID) async throws -> URL {
        let maxDimension = kind.maxDimension
        let jpeg = try await Task.detached(priority: .userInitiated) {
            try ProfileMediaFiles.downscaledJPEG(imageData, maxDimension: maxDimension)
        }.value
        return try await upload(jpeg, kind)
    }

    func storeVideo(fileAt fileURL: URL,
                    for userID: UUID,
                    progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        // Straight up, unmodified. The client already exported H.264/mp4 at a
        // sane size; re-encoding here would cost a second pass and quality
        // for nothing.
        try await uploadVideo(fileURL, progress)
    }

    func remove(_ url: URL) async {
        // Server-side deletion is a later phase; local files still get swept.
        guard url.isFileURL else { return }
        await LocalProfileMediaStore().remove(url)
    }
}
