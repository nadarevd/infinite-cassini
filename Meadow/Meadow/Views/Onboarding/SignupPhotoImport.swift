import SwiftUI
import PhotosUI
import ImageIO

/// Turning a picked photo into something the app can hold.
///
/// Shared by the avatar and the banner: both want a bounded decode off the UI
/// thread and then a crop, and the only thing that differs is the shape of the
/// window. A 48MP original has no business occupying hundreds of megabytes on
/// its way to becoming a 512px avatar.
enum SignupPhotoImport {
    enum Failure: Error { case unreadable }

    static func load(_ item: PhotosPickerItem) async throws -> UIImage {
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw Failure.unreadable
        }
        try Task.checkCancellation()
        let image = await Task.detached(priority: .userInitiated) { downsample(data) }.value
        try Task.checkCancellation()
        guard let image else { throw Failure.unreadable }
        return image
    }

    nonisolated private static func downsample(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData,
            [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600,
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}
