import ImageIO
import UIKit
import UniformTypeIdentifiers

extension UIImage {
    /// JPEG with no metadata: no GPS, no camera make or model, no capture
    /// time. Every photo that leaves the device goes through this.
    ///
    /// `jpegData(compressionQuality:)` happens not to copy a library photo's
    /// GPS today, because `UIImage` drops the source's properties, but that
    /// is UIKit's behaviour rather than a promise. Writing through ImageIO
    /// with only the compression option makes it one. The pixels are drawn
    /// upright first, so nothing depends on an orientation tag either.
    func strippedJPEG(quality: CGFloat) -> Data? {
        guard let cgImage = normalizedUpright().cgImage else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        let options = [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        CGImageDestinationAddImage(destination, cgImage, options)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
