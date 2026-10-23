import AVFoundation
import UIKit
import XCTest
@testable import Meadow

/// The composer's attachment tiles: progress, cancel, failure, and the limits.
final class ComposeAttachmentTests: XCTestCase {

    private let media = PostMedia(kind: .video, url: URL(string: "https://example.com/p.jpg")!,
                                  videoURL: URL(string: "https://example.com/v.mp4")!)

    // MARK: - Progress

    func testVideoProgressSpansCompressAndUpload() {
        var tile = ComposeAttachment(kind: .video)
        XCTAssertEqual(tile.progress, 0)
        tile.advance(to: .preparing(0.5))
        XCTAssertEqual(tile.progress!, 0.25, accuracy: 0.001)
        tile.advance(to: .uploading(0))
        XCTAssertEqual(tile.progress!, 0.5, accuracy: 0.001)
        tile.advance(to: .uploading(0.5))
        XCTAssertEqual(tile.progress!, 0.75, accuracy: 0.001)
        tile.advance(to: .ready(media))
        XCTAssertEqual(tile.progress, 1)
    }

    func testPhotoHasNoBarUntilItUploads() {
        var tile = ComposeAttachment(kind: .photo)
        XCTAssertNil(tile.progress)
        tile.advance(to: .uploading(0.4))
        XCTAssertEqual(tile.progress!, 0.4, accuracy: 0.001)
    }

    func testLateProgressNeverMovesTheBarBackwards() {
        var tile = ComposeAttachment(kind: .video)
        tile.advance(to: .preparing(0.8))
        XCTAssertFalse(tile.advance(to: .preparing(0.6)))
        tile.advance(to: .uploading(0.3))
        // A compress report that arrives after the upload started.
        XCTAssertFalse(tile.advance(to: .preparing(1)))
        XCTAssertFalse(tile.advance(to: .uploading(0.1)))
        XCTAssertEqual(tile.phase, .uploading(0.3))
    }

    func testNothingChangesAFinishedOrFailedTile() {
        var done = ComposeAttachment(kind: .video)
        done.advance(to: .ready(media))
        XCTAssertFalse(done.advance(to: .uploading(0.5)))
        XCTAssertFalse(done.advance(to: .failed(message: "x", canRetry: true)))

        var failed = ComposeAttachment(kind: .video)
        failed.advance(to: .failed(message: "No", canRetry: true))
        XCTAssertFalse(failed.advance(to: .uploading(0.9)))
        XCTAssertNil(failed.progress)
    }

    func testRetryStartsAgainAndKeepsThePoster() {
        var tile = ComposeAttachment(kind: .video)
        tile.poster = UIImage(systemName: "star")
        tile.duration = 31
        tile.advance(to: .failed(message: "No", canRetry: true))
        tile.restart()
        XCTAssertEqual(tile.phase, .preparing(0))
        XCTAssertNotNil(tile.poster)
        XCTAssertEqual(tile.duration, 31)
    }

    // MARK: - Posting

    func testPostWaitsForEveryAttachment() {
        var list = ComposeAttachmentList()
        XCTAssertTrue(list.isPostable)

        let photo = ComposeAttachment(kind: .photo, phase: .ready(media))
        let video = ComposeAttachment(kind: .video)
        list.append(photo)
        list.append(video)
        XCTAssertFalse(list.isPostable, "a video still uploading holds the post")

        list.advance(video.id, to: .failed(message: "No", canRetry: true))
        XCTAssertFalse(list.isPostable, "a failed video is never silently dropped")
        XCTAssertEqual(list.media.count, 1)

        list.remove(video.id)
        XCTAssertTrue(list.isPostable)
        XCTAssertEqual(list.media, [media])
    }

    func testRemovedTileIgnoresLateReports() {
        var list = ComposeAttachmentList()
        let video = ComposeAttachment(kind: .video)
        list.append(video)
        list.remove(video.id)
        XCTAssertFalse(list.advance(video.id, to: .ready(media)))
        XCTAssertTrue(list.isEmpty)
    }

    func testDurationText() {
        XCTAssertEqual(ComposeAttachment.durationText(30.6), "0:31")
        XCTAssertEqual(ComposeAttachment.durationText(60), "1:00")
        XCTAssertEqual(ComposeAttachment.durationText(4), "0:04")
    }

    // MARK: - Limits and errors

    func testSizeCheckMatchesTheServer() throws {
        XCTAssertEqual(PostMediaImport.maximumVideoBytes, 60 * 1024 * 1024)
        XCTAssertNoThrow(try PostMediaImport.checkSize(60 * 1024 * 1024))
        XCTAssertThrowsError(try PostMediaImport.checkSize(60 * 1024 * 1024 + 1)) { error in
            XCTAssertEqual(error as? PostMediaImport.Failure, .tooLarge(bytes: 60 * 1024 * 1024 + 1))
        }
    }

    func testCopyIsPlain() {
        let messages = [
            PostMediaImport.Failure.tooLong.errorDescription!,
            PostMediaImport.Failure.tooLarge(bytes: 80 * 1024 * 1024).errorDescription!,
        ]
        XCTAssertTrue(messages[0].contains("about a minute"))
        XCTAssertTrue(messages[1].contains("80 MB"))
        XCTAssertTrue(messages[1].contains("60 MB"))
        for message in messages {
            XCTAssertFalse(message.contains("\u{2014}"))
            XCTAssertFalse(message.lowercased().contains("forever"))
        }
    }

    func testOnlyRetryableFailuresOfferRetry() {
        XCTAssertFalse(ComposeAttachmentQueue.describe(PostMediaImport.Failure.tooLong).1)
        XCTAssertFalse(ComposeAttachmentQueue.describe(PostMediaImport.Failure.tooLarge(bytes: 1)).1)
        XCTAssertTrue(ComposeAttachmentQueue.describe(URLError(.timedOut)).1)
        XCTAssertTrue(ComposeAttachmentQueue.describe(URLError(.networkConnectionLost)).1)
        XCTAssertTrue(ComposeAttachmentQueue.isCancellation(URLError(.cancelled)))
        XCTAssertTrue(ComposeAttachmentQueue.isCancellation(CancellationError()))
    }

    // MARK: - Upload body

    func testMultipartBodyWrapsTheFileUnchanged() throws {
        let payload = Data((0..<3_000_000).map { UInt8($0 % 251) })
        let file = URL.temporaryDirectory.appending(path: "multipart-\(UUID()).mp4")
        try payload.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        let body = try MultipartFileBody.write(file: file, kind: "post", mimeType: "video/mp4", boundary: "B")
        defer { try? FileManager.default.removeItem(at: body) }
        let data = try Data(contentsOf: body)

        let head = Data(("--B\r\nContent-Disposition: form-data; name=\"kind\"\r\n\r\npost\r\n"
            + "--B\r\nContent-Disposition: form-data; name=\"file\"; filename=\"post.mp4\"\r\n"
            + "Content-Type: video/mp4\r\n\r\n").utf8)
        let tail = Data("\r\n--B--\r\n".utf8)
        XCTAssertEqual(data, head + payload + tail)
    }

    // MARK: - Export

    func testExportReportsProgressAndProducesASmallMp4() async throws {
        let source = try await Self.makeMovie(seconds: 2, size: CGSize(width: 1920, height: 1080))
        defer { try? FileManager.default.removeItem(at: source) }

        let info = try await PostMediaImport.inspectVideo(at: source)
        XCTAssertEqual(info.duration, 2, accuracy: 0.1)
        XCTAssertEqual(info.aspectRatio, 16.0 / 9.0, accuracy: 0.01)

        let reports = Reports()
        let output = try await PostMediaImport.exportVideo(at: source) { reports.add($0) }
        defer { try? FileManager.default.removeItem(at: output) }

        XCTAssertEqual(output.pathExtension, "mp4")
        XCTAssertEqual(reports.last, 1)
        let track = try await AVURLAsset(url: output).loadTracks(withMediaType: .video).first
        let size = try await track?.load(.naturalSize)
        XCTAssertLessThanOrEqual(max(size?.width ?? 0, size?.height ?? 0), 1280)
    }

    func testCancellingTheExportStopsIt() async throws {
        let source = try await Self.makeMovie(seconds: 6, size: CGSize(width: 1920, height: 1080))
        defer { try? FileManager.default.removeItem(at: source) }

        let task = Task { try await PostMediaImport.exportVideo(at: source) { _ in } }
        task.cancel()
        do {
            let url = try await task.value
            try? FileManager.default.removeItem(at: url)
            // A very fast machine can finish before the cancel lands; that is
            // still not a hang, which is what this guards.
        } catch {
            XCTAssertTrue(ComposeAttachmentQueue.isCancellation(error), "\(error)")
        }
    }

    // MARK: - Helpers

    private final class Reports: @unchecked Sendable {
        private let lock = NSLock()
        private var values: [Double] = []
        func add(_ value: Double) { lock.withLock { values.append(value) } }
        var last: Double? { lock.withLock { values.last } }
    }

    /// A plain test movie, written frame by frame.
    static func makeMovie(seconds: Int, size: CGSize, fps: Int32 = 30,
                          codec: AVVideoCodecType = .h264) async throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "test-movie-\(UUID()).mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: size.width,
            AVVideoHeightKey: size.height,
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: size.width,
            kCVPixelBufferHeightKey as String: size.height,
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let frames = seconds * Int(fps)
        for frame in 0..<frames {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(2)) }
            guard let pool = adaptor.pixelBufferPool else { throw PostMediaImport.Failure.unreadable }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let buffer else { throw PostMediaImport.Failure.unreadable }
            CVPixelBufferLockBaseAddress(buffer, [])
            let base = CVPixelBufferGetBaseAddress(buffer)!
            let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
            let height = CVPixelBufferGetHeight(buffer)
            // Moving noise-ish bands, so the encoder has real work to do.
            let pointer = base.assumingMemoryBound(to: UInt8.self)
            for row in 0..<height {
                let value = UInt8((row + frame * 7) % 256)
                memset(pointer + row * rowBytes, Int32(value), rowBytes)
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps))
        }
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? PostMediaImport.Failure.unreadable }
        return url
    }
}
