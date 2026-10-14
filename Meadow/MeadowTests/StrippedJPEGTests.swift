import ImageIO
import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import Meadow

/// Photos leave the device with no location, camera or capture time.
final class StrippedJPEGTests: XCTestCase {

    /// A JPEG the way a phone writes one: GPS, make and model, capture time.
    private func taggedPhoto() throws -> Data {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 30), format: format).image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 40, height: 30))
        }
        let cgImage = try XCTUnwrap(image.cgImage)
        let data = NSMutableData()
        let type = UTType.jpeg.identifier as CFString
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type, 1, nil))
        let properties: [CFString: Any] = [
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 43.65, kCGImagePropertyGPSLatitudeRef: "N",
                                            kCGImagePropertyGPSLongitude: 79.38, kCGImagePropertyGPSLongitudeRef: "W"],
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "Apple", kCGImagePropertyTIFFModel: "iPhone"],
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:10:14 09:41:00"]
        ]
        CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func properties(_ data: Data) throws -> [CFString: Any] {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        return try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }

    func testOutputHasNoGPSCameraOrTime() throws {
        let original = try taggedPhoto()
        XCTAssertNotNil(try properties(original)[kCGImagePropertyGPSDictionary], "the fixture carries GPS")

        let image = try XCTUnwrap(UIImage(data: original))
        let stripped = try XCTUnwrap(image.strippedJPEG(quality: 0.9))
        let out = try properties(stripped)

        XCTAssertNil(out[kCGImagePropertyGPSDictionary], "no location")
        let tiff = out[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        XCTAssertNil(tiff?[kCGImagePropertyTIFFMake])
        XCTAssertNil(tiff?[kCGImagePropertyTIFFModel])
        let exif = out[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertNil(exif?[kCGImagePropertyExifDateTimeOriginal], "no capture time")
        XCTAssertEqual(out[kCGImagePropertyPixelWidth] as? Int, 40, "still the same picture")
    }

    func testProfileDownscaleIsStrippedToo() throws {
        let jpeg = try ProfileMediaFiles.downscaledJPEG(try taggedPhoto(), maxDimension: 20)
        XCTAssertNil(try properties(jpeg)[kCGImagePropertyGPSDictionary])
    }
}
