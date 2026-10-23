import Foundation
import PhotosUI
import SwiftUI
import UIKit

/// One attachment in the composer, from the moment it is picked.
///
/// A tile exists before anything is known about the file, so the person sees
/// their pick land straight away (the way X and the photos path already
/// behave) and watches it fill in, instead of staring at a spinner.
struct ComposeAttachment: Identifiable {
    enum Kind: Equatable { case photo, video }

    enum Phase: Equatable {
        /// Loading and compressing. For video, the export's fraction done.
        case preparing(Double)
        /// Bytes sent, 0 to 1.
        case uploading(Double)
        case ready(PostMedia)
        /// `canRetry` is false when trying again cannot help (too long, too big).
        case failed(message: String, canRetry: Bool)

        fileprivate var rank: Int {
            switch self {
            case .preparing: return 0
            case .uploading: return 1
            case .ready, .failed: return 2
            }
        }
    }

    /// Share of the bar given to compressing; the rest is the upload.
    static let prepareShare = 0.5

    let id: UUID
    let kind: Kind
    var poster: UIImage?
    var duration: TimeInterval?
    private(set) var phase: Phase

    init(id: UUID = UUID(), kind: Kind, phase: Phase = .preparing(0)) {
        self.id = id
        self.kind = kind
        self.phase = phase
    }

    /// One bar across both steps, 0 to 1, or nil when there is nothing to
    /// measure (a photo still loading, or a failure).
    var progress: Double? {
        switch phase {
        case .preparing(let done):
            return kind == .video ? Self.clamp(done) * Self.prepareShare : nil
        case .uploading(let sent):
            return kind == .video
                ? Self.prepareShare + Self.clamp(sent) * (1 - Self.prepareShare)
                : Self.clamp(sent)
        case .ready:
            return 1
        case .failed:
            return nil
        }
    }

    var isReady: Bool { if case .ready = phase { return true } else { return false } }
    var isFailed: Bool { if case .failed = phase { return true } else { return false } }
    var isBusy: Bool { !isReady && !isFailed }
    var media: PostMedia? { if case .ready(let media) = phase { return media } else { return nil } }

    /// Moves forward. Progress reports arrive from other threads and can land
    /// late or out of order, so a report that would move the bar backwards,
    /// or arrive after the attachment finished or failed, is dropped.
    /// Returns whether anything changed.
    @discardableResult
    mutating func advance(to next: Phase) -> Bool {
        switch (phase, next) {
        case (.ready, _), (.failed, _):
            return false
        case (.preparing(let now), .preparing(let new)) where new < now,
             (.uploading(let now), .uploading(let new)) where new < now:
            return false
        default:
            guard next.rank >= phase.rank else { return false }
            phase = next
            return true
        }
    }

    /// Back to the start after a failure, keeping the poster and duration.
    mutating func restart() {
        guard isFailed else { return }
        phase = .preparing(0)
    }

    private static func clamp(_ value: Double) -> Double {
        value.isFinite ? min(max(value, 0), 1) : 0
    }

    /// "0:31", "1:00".
    static func durationText(_ seconds: TimeInterval) -> String {
        let whole = max(Int(seconds.rounded()), 0)
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }
}

/// The attachments in one composer, and whether they can be posted.
struct ComposeAttachmentList {
    private(set) var items: [ComposeAttachment] = []

    var isEmpty: Bool { items.isEmpty }
    var count: Int { items.count }
    var isBusy: Bool { items.contains { $0.isBusy } }
    var hasFailure: Bool { items.contains { $0.isFailed } }
    /// Only when every tile has finished uploading. A post never goes out
    /// with a video still on its way, or one that failed.
    var isPostable: Bool { !isBusy && !hasFailure }
    var media: [PostMedia] { items.compactMap(\.media) }

    subscript(id: UUID) -> ComposeAttachment? { items.first { $0.id == id } }

    mutating func append(_ item: ComposeAttachment) { items.append(item) }

    mutating func remove(_ id: UUID) { items.removeAll { $0.id == id } }

    @discardableResult
    mutating func advance(_ id: UUID, to phase: ComposeAttachment.Phase) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        return items[index].advance(to: phase)
    }

    mutating func update(_ id: UUID, _ change: (inout ComposeAttachment) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
    }
}

/// Runs the work behind each tile: load, compress, upload. Removing a tile
/// cancels its work and deletes its temporary files.
@MainActor
@Observable
final class ComposeAttachmentQueue {
    private(set) var list = ComposeAttachmentList()

    private enum Source {
        case photo(PhotosPickerItem)
        case video(PhotosPickerItem)
    }

    private var sources: [UUID: Source] = [:]
    /// The imported original, kept so Retry does not go back to the library.
    private var imported: [UUID: URL] = [:]
    private var posters: [UUID: PostMediaImport.VideoInfo] = [:]
    private var tasks: [UUID: Task<Void, Never>] = [:]

    private let store: () -> ProfileMediaStore
    private let userID: () -> UUID

    init(store: @escaping () -> ProfileMediaStore, userID: @escaping () -> UUID) {
        self.store = store
        self.userID = userID
    }

    /// Already uploaded, from a draft that failed to send.
    func restore(_ media: [PostMedia]) {
        for item in media {
            list.append(ComposeAttachment(id: item.id,
                                          kind: item.kind == .video ? .video : .photo,
                                          phase: .ready(item)))
        }
    }

    func add(_ items: [PhotosPickerItem]) {
        for item in items {
            let isVideo = PostMediaImport.isVideo(item)
            let tile = ComposeAttachment(kind: isVideo ? .video : .photo)
            list.append(tile)
            sources[tile.id] = isVideo ? .video(item) : .photo(item)
            start(tile.id)
        }
    }

    func remove(_ id: UUID) {
        tasks[id]?.cancel()
        tasks[id] = nil
        list.remove(id)
        sources[id] = nil
        posters[id] = nil
        if let url = imported.removeValue(forKey: id) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    func retry(_ id: UUID) {
        list.update(id) { $0.restart() }
        start(id)
    }

    /// The composer closed: stop everything and clean up.
    func discard() {
        for id in tasks.keys { tasks[id]?.cancel() }
        tasks = [:]
        for url in imported.values { try? FileManager.default.removeItem(at: url) }
        imported = [:]
    }

    // MARK: - Work

    private func start(_ id: UUID) {
        guard let source = sources[id] else { return }
        tasks[id]?.cancel()
        tasks[id] = Task { [weak self] in
            guard let self else { return }
            do {
                switch source {
                case .photo(let item): try await self.runPhoto(id, item)
                case .video(let item): try await self.runVideo(id, item)
                }
            } catch {
                guard !Self.isCancellation(error), !Task.isCancelled else { return }
                let (message, canRetry) = Self.describe(error)
                self.list.advance(id, to: .failed(message: message, canRetry: canRetry))
            }
            self.tasks[id] = nil
        }
    }

    private func runPhoto(_ id: UUID, _ item: PhotosPickerItem) async throws {
        let photo = try await PostMediaImport.preparePhoto(item)
        try Task.checkCancellation()
        list.update(id) { $0.poster = UIImage(data: photo.jpeg) }
        list.advance(id, to: .uploading(0))
        let url = try await store().store(photo.jpeg, kind: .post, for: userID())
        try Task.checkCancellation()
        list.advance(id, to: .ready(PostMedia(kind: .photo, url: url, aspectRatio: photo.aspectRatio)))
    }

    private func runVideo(_ id: UUID, _ item: PhotosPickerItem) async throws {
        let original: URL
        if let kept = imported[id] {
            original = kept
        } else {
            original = try await PostMediaImport.loadVideo(item)
            guard list[id] != nil else {
                try? FileManager.default.removeItem(at: original)
                throw CancellationError()
            }
            imported[id] = original
        }

        let info: PostMediaImport.VideoInfo
        if let kept = posters[id] {
            info = kept
        } else {
            info = try await PostMediaImport.inspectVideo(at: original)
            posters[id] = info
            list.update(id) {
                $0.poster = info.poster
                $0.duration = info.duration
            }
        }
        try Task.checkCancellation()

        let exported = try await PostMediaImport.exportVideo(at: original) { [weak self] done in
            Task { @MainActor in self?.list.advance(id, to: .preparing(done)) }
        }
        defer { try? FileManager.default.removeItem(at: exported) }
        try Task.checkCancellation()

        list.advance(id, to: .uploading(0))
        let store = store()
        let me = userID()
        // Poster first, so a failed video upload does not leave a row
        // pointing at a movie with nothing to draw while it loads.
        let posterURL = try await store.store(info.posterData, kind: .post, for: me)
        try Task.checkCancellation()
        let videoURL = try await store.storeVideo(fileAt: exported, for: me) { [weak self] sent in
            Task { @MainActor in self?.list.advance(id, to: .uploading(sent)) }
        }
        try Task.checkCancellation()

        list.advance(id, to: .ready(PostMedia(kind: .video, url: posterURL,
                                              aspectRatio: info.aspectRatio, videoURL: videoURL)))
        if let url = imported.removeValue(forKey: id) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: - Errors

    nonisolated static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let url = error as? URLError, url.code == .cancelled { return true }
        return false
    }

    /// What the tile says, and whether Retry is worth offering.
    nonisolated static func describe(_ error: Error) -> (String, Bool) {
        if let failure = error as? PostMediaImport.Failure {
            switch failure {
            case .tooLong, .tooLarge: return (failure.errorDescription ?? "", false)
            case .unreadable: return (failure.errorDescription ?? "", false)
            case .exportFailed: return (failure.errorDescription ?? "", true)
            }
        }
        if let url = error as? URLError {
            switch url.code {
            case .timedOut:
                return ("The upload took too long. Check your connection and try again.", true)
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return ("You're offline. Check your connection and try again.", true)
            default:
                return ("The upload didn't go through. Try again.", true)
            }
        }
        if case AuthError.http(let status, _, _)? = error as? AuthError, status == 413 {
            return ("This file is too large to post. Try a shorter clip.", false)
        }
        return ("That attachment couldn't be added. Try again.", true)
    }
}
