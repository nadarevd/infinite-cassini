import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Turns something picked from the photo library into something postable.
///
/// Video is split into steps so the composer can show a tile the moment
/// something is picked and fill it in as each step finishes:
/// `loadVideo` (a file copy, no transcode) -> `inspectVideo` (duration and
/// poster frame, a fraction of a second) -> `exportVideo` (720p H.264 mp4,
/// with progress) -> upload from disk.
enum PostMediaImport {

    /// Longer than most things worth posting, short enough that the export
    /// finishes while somebody is still writing the words to go with it.
    static let maximumDuration: TimeInterval = 60

    /// The server's ceiling for one video (MAX_VIDEO_BYTES in the auth
    /// service). Checked here so a too-big file is refused before it spends
    /// anyone's data plan, not after.
    static let maximumVideoBytes: Int64 = 60 * 1024 * 1024

    enum Failure: LocalizedError, Equatable {
        case unreadable
        case tooLong
        case tooLarge(bytes: Int64)
        case exportFailed(String)

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "That file couldn't be read."
            case .tooLong:
                return "Videos can be up to about a minute. Trim it and try again."
            case .tooLarge(let bytes):
                let megabytes = Int((Double(bytes) / 1_048_576).rounded(.up))
                let limit = Int(maximumVideoBytes / 1_048_576)
                return "This video is \(megabytes) MB after compressing, and the limit is \(limit) MB. Try a shorter clip."
            case .exportFailed(let why):
                return "That video couldn't be prepared. \(why)"
            }
        }
    }

    /// A movie on its way in from the picker.
    ///
    /// Loaded as a file, never as `Data`: a minute of 4K is hundreds of
    /// megabytes, and `Data` would hold all of it in memory at once.
    struct Movie: Transferable {
        let url: URL

        static var transferRepresentation: some TransferRepresentation {
            FileRepresentation(contentType: .movie) { movie in
                SentTransferredFile(movie.url)
            } importing: { received in
                // Moved out of the inbox immediately: the received file is
                // deleted the moment this closure returns. A move is a rename
                // on the same volume; a copy of a big movie is not free.
                let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
                let copy = URL.temporaryDirectory
                    .appending(path: "meadow-import-\(UUID().uuidString).\(ext)")
                do {
                    try FileManager.default.moveItem(at: received.file, to: copy)
                } catch {
                    try FileManager.default.copyItem(at: received.file, to: copy)
                }
                return Movie(url: copy)
            }
        }
    }

    /// A photo, ready to upload.
    struct Photo {
        var jpeg: Data
        var aspectRatio: Double
    }

    /// What can be known about a video before the slow part starts.
    struct VideoInfo {
        var duration: TimeInterval
        /// JPEG, for the upload. The poster frame a feed shows before play.
        var posterData: Data
        var poster: UIImage
        var aspectRatio: Double
    }

    static func isVideo(_ item: PhotosPickerItem) -> Bool {
        item.supportedContentTypes.contains { $0.conforms(to: .movie) }
    }

    static func preparePhoto(_ item: PhotosPickerItem) async throws -> Photo {
        let image = try await SignupPhotoImport.load(item)
        guard let data = image.strippedJPEG(quality: 0.9) else { throw Failure.unreadable }
        return Photo(jpeg: data, aspectRatio: image.size.width / max(image.size.height, 1))
    }

    /// Copies the picked movie into a temporary file. The caller owns it.
    static func loadVideo(_ item: PhotosPickerItem) async throws -> URL {
        guard let movie = try await item.loadTransferable(type: Movie.self) else {
            throw Failure.unreadable
        }
        if Task.isCancelled {
            try? FileManager.default.removeItem(at: movie.url)
            throw CancellationError()
        }
        return movie.url
    }

    /// Duration and poster frame. Refuses a video over the length limit here,
    /// before any time is spent compressing it.
    static func inspectVideo(at url: URL) async throws -> VideoInfo {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw Failure.unreadable }
        guard duration <= maximumDuration + 0.5 else { throw Failure.tooLong }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1280, height: 1280)
        // Not frame zero: the first frame of a handheld clip is often a blur
        // or a lens cap. A third of a second in is reliably the shot.
        let time = CMTime(seconds: min(0.33, duration / 2), preferredTimescale: 600)
        let (cgImage, _) = try await generator.image(at: time)
        let image = UIImage(cgImage: cgImage)
        guard let data = image.strippedJPEG(quality: 0.85) else { throw Failure.unreadable }
        return VideoInfo(duration: duration,
                         posterData: data,
                         poster: image,
                         aspectRatio: image.size.width / max(image.size.height, 1))
    }

    /// Re-encodes to 720p H.264 in an mp4 container and checks the result
    /// fits under the server's limit. Returns a temporary file the caller owns.
    ///
    /// Straight off an iPhone a minute of 4K HEVC is hundreds of megabytes and
    /// in a container Safari will not play. Cancelling the calling task
    /// cancels the export.
    static func exportVideo(at url: URL,
                            progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let asset = AVURLAsset(url: url)
        let fits720p = await AVAssetExportSession.compatibility(
            ofExportPreset: AVAssetExportPreset1280x720, with: asset, outputFileType: .mp4)
        let preset = fits720p ? AVAssetExportPreset1280x720 : AVAssetExportPresetMediumQuality

        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw Failure.exportFailed("No compatible export preset.")
        }
        let output = URL.temporaryDirectory.appending(path: "meadow-export-\(UUID().uuidString).mp4")
        try? FileManager.default.removeItem(at: output)

        // Puts the moov atom at the front, so a player can start before the
        // whole file has arrived.
        session.shouldOptimizeForNetworkUse = true
        // Strips where it was filmed (often someone's home) and other
        // identifying metadata, keeping only what playback needs.
        session.metadataItemFilter = .forSharing()

        let watcher = Task {
            for await state in session.states(updateInterval: 0.1) {
                if case .exporting(let exportProgress) = state {
                    progress(exportProgress.fractionCompleted)
                }
            }
        }
        defer { watcher.cancel() }

        do {
            try await session.export(to: output, as: .mp4)
        } catch is CancellationError {
            try? FileManager.default.removeItem(at: output)
            throw CancellationError()
        } catch {
            try? FileManager.default.removeItem(at: output)
            if Task.isCancelled { throw CancellationError() }
            throw Failure.exportFailed(error.localizedDescription)
        }
        progress(1)

        let size = (try? FileManager.default.attributesOfItem(atPath: output.path)[.size] as? Int64) ?? 0
        do {
            try checkSize(size)
        } catch {
            try? FileManager.default.removeItem(at: output)
            throw error
        }
        return output
    }

    /// Throws `.tooLarge` for a file the server would refuse.
    static func checkSize(_ bytes: Int64) throws {
        if bytes > maximumVideoBytes { throw Failure.tooLarge(bytes: bytes) }
    }
}
