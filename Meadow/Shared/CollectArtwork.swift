import Foundation
import UIKit

/// Small album covers for the auto-collect Live Activity, shared through the
/// App Group container.
///
/// The app writes them (it has the network and the artwork cache); the
/// extension only reads. Files are named by seed id, so the activity's state
/// carries a short name per cover instead of any image bytes.
enum CollectArtwork {
    static let appGroup = "group.com.dnadarevic.Meadow"

    /// The covers folder, or nil when the App Group is not provisioned, in
    /// which case the banner falls back to plain placeholders.
    static var directory: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: "CollectArtwork", directoryHint: .isDirectory)
    }

    /// Reads a cover written by `save`. Called from the widget extension.
    static func image(named name: String?) -> UIImage? {
        guard let name, let url = directory?.appending(path: name) else { return nil }
        return UIImage(contentsOfFile: url.path(percentEncoded: false))
    }

    /// Writes `image` scaled down to `side` pixels square and returns its file
    /// name. Live Activity extensions have a tight memory budget, so the
    /// covers are kept tiny.
    @discardableResult
    static func save(_ image: UIImage, id: String, side: CGFloat = 192) -> String? {
        guard let directory else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let scaled = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let ratio = max(side / image.size.width, side / image.size.height)
            let size = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2,
                                  width: size.width, height: size.height))
        }
        guard let data = scaled.jpegData(compressionQuality: 0.8) else { return nil }
        let name = fileName(for: id)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: directory.appending(path: name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func fileName(for id: String) -> String { "\(id).jpg" }

    /// Clears every cover, at the start of a new session.
    static func removeAll() {
        guard let directory else { return }
        try? FileManager.default.removeItem(at: directory)
    }
}
