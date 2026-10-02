import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Turns something picked from the photo library into something postable.
///
/// A picked video used to be stored as its first frame and tagged `.video`,
/// which meant no video bytes ever left the phone and the badge was a promise
/// nothing kept. This does the actual work: exports H.264/mp4 at a sensible
/// size, pulls a poster frame, and hands back both.
enum PostMediaImport {

    /// Longer than most things worth posting, short enough that the export
    /// finishes while somebody is still writing the words to go with it.
    static let maximumDuration: TimeInterval = 60

    enum Failure: LocalizedError {
        case unreadable
        case tooLong
        case exportFailed(String)

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "That file couldn't be read."
            case .tooLong:
                return "Videos can be up to \(Int(maximumDuration)) seconds. Trim it and try again."
            case .exportFailed(let why):
                return "That video couldn't be prepared. \(why)"
            }
        }
    }

    /// A movie on its way in from the picker.
    ///
    /// `PhotosPickerItem` will only hand over a video as a file, so it lands
    /// in a temporary directory and is cleaned up after the export.
    struct Movie: Transferable {
        let url: URL

        static var transferRepresentation: some TransferRepresentation {
            FileRepresentation(contentType: .movie) { movie in
                SentTransferredFile(movie.url)
            } importing: { received in
                // Copied out of the inbox immediately: the received file is
                // deleted the moment this closure returns.
                let copy = URL.temporaryDirectory
                    .appending(path: "meadow-import-\(UUID().uuidString).mov")
                try? FileManager.default.removeItem(at: copy)
                try FileManager.default.copyItem(at: received.file, to: copy)
                return Movie(url: copy)
            }
        }
    }

    /// The result of preparing one attachment.
    struct Prepared {
        var kind: PostMedia.Kind
        /// JPEG. The image itself for a photo; the poster frame for a video.
        var posterData: Data
        /// mp4, for a video only.
        var videoData: Data?
        var aspectRatio: Double
    }

    static func isVideo(_ item: PhotosPickerItem) -> Bool {
        item.supportedContentTypes.contains { $0.conforms(to: .movie) }
    }

    static func prepare(_ item: PhotosPickerItem) async throws -> Prepared {
        if isVideo(item) { return try await prepareVideo(item) }

        let image = try await SignupPhotoImport.load(item)
        guard let data = image.jpegData(compressionQuality: 0.9) else { throw Failure.unreadable }
        return Prepared(kind: .photo,
                        posterData: data,
                        videoData: nil,
                        aspectRatio: image.size.width / max(image.size.height, 1))
    }

    private static func prepareVideo(_ item: PhotosPickerItem) async throws -> Prepared {
        guard let movie = try await item.loadTransferable(type: Movie.self) else {
            throw Failure.unreadable
        }
        defer { try? FileManager.default.removeItem(at: movie.url) }

        let asset = AVURLAsset(url: movie.url)
        let duration = try await asset.load(.duration)
        guard duration.seconds.isFinite, duration.seconds > 0 else { throw Failure.unreadable }
        guard duration.seconds <= maximumDuration + 0.5 else { throw Failure.tooLong }

        let exported = try await export(asset)
        defer { try? FileManager.default.removeItem(at: exported) }
        let videoData = try Data(contentsOf: exported)

        let (poster, ratio) = try await posterFrame(asset)
        return Prepared(kind: .video, posterData: poster, videoData: videoData, aspectRatio: ratio)
    }

    /// Re-encodes to 720p H.264 in an mp4 container.
    ///
    /// Straight off an iPhone a minute of 4K HEVC is hundreds of megabytes and
    /// in a container Safari will not play. This is the difference between a
    /// post that uploads on a train and one that does not upload at all.
    private static func export(_ asset: AVURLAsset) async throws -> URL {
        let presets = AVAssetExportSession.exportPresets(compatibleWith: asset)
        let preset = presets.contains(AVAssetExportPreset1280x720)
            ? AVAssetExportPreset1280x720
            : AVAssetExportPresetMediumQuality

        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw Failure.exportFailed("No compatible export preset.")
        }
        let output = URL.temporaryDirectory.appending(path: "meadow-export-\(UUID().uuidString).mp4")
        try? FileManager.default.removeItem(at: output)

        session.outputURL = output
        session.outputFileType = .mp4
        // Puts the moov atom at the front, so a player can start before the
        // whole file has arrived. Without it a feed video buffers to 100%
        // before showing a single frame.
        session.shouldOptimizeForNetworkUse = true
        // Strips where it was filmed (often someone's home) and other
        // identifying metadata, keeping only what playback needs.
        session.metadataItemFilter = .forSharing()

        await session.export()

        switch session.status {
        case .completed:
            return output
        case .cancelled:
            throw Failure.exportFailed("It was cancelled.")
        default:
            throw Failure.exportFailed(session.error?.localizedDescription ?? "Unknown error.")
        }
    }

    /// The frame a feed shows before anybody presses play.
    private static func posterFrame(_ asset: AVURLAsset) async throws -> (Data, Double) {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1280, height: 1280)

        // Not frame zero: the first frame of a handheld clip is often a blur
        // or a lens cap. A third of a second in is reliably the shot.
        let time = CMTime(seconds: 0.33, preferredTimescale: 600)
        let (cgImage, _) = try await generator.image(at: time)
        let image = UIImage(cgImage: cgImage)
        guard let data = image.jpegData(compressionQuality: 0.85) else { throw Failure.unreadable }
        return (data, image.size.width / max(image.size.height, 1))
    }
}
