import XCTest
@testable import Meadow

/// A Music app queue that records what it was asked and answers as told.
private actor FakeQueue: MusicQueueing {
    var access: MusicLibraryAccess = .available
    var failure: Error?
    var placement: MusicQueuePlacement = .queued
    private(set) var queued: [String] = []

    func set(access: MusicLibraryAccess) { self.access = access }
    func set(failure: Error?) { self.failure = failure }
    func set(placement: MusicQueuePlacement) { self.placement = placement }

    func queueAccess() async -> MusicLibraryAccess { access }

    func enqueue(catalogID: String) async throws -> MusicQueuePlacement {
        if let failure { throw failure }
        queued.append(catalogID)
        return placement
    }
}

@MainActor
final class AppleMusicQueueTests: XCTestCase {
    private func track(_ id: String, provider: MusicProviderKind = .appleMusic) -> MusicTrack {
        MusicTrack(provider: provider, providerTrackID: id, title: "Song", artistName: "Artist")
    }

    private func queue(_ fake: FakeQueue) async -> AppleMusicQueue {
        let queue = AppleMusicQueue(player: fake)
        await queue.refreshAccess()
        return queue
    }

    func testCatalogIDOnlyForStoreSongs() {
        check(AppleMusicQueue.catalogID(of: track("1440857781")) == "1440857781", "Apple Music id")
        check(AppleMusicQueue.catalogID(of: track("123", provider: .previewCatalog)) == "123",
              "iTunes ids are store ids")
        check(AppleMusicQueue.catalogID(of: track("library-42")) == nil, "library-only song has none")
        check(AppleMusicQueue.catalogID(of: track("abc", provider: .spotify)) == nil, "other providers have none")
    }

    func testOfferedOnlyForAppleMusicWithAccess() async {
        let fake = FakeQueue()
        let queue = await queue(fake)
        check(queue.isOffered(track("1"), provider: .appleMusic), "subscriber, store song")
        check(!queue.isOffered(track("1"), provider: .previewCatalog), "preview catalog hides it")
        check(!queue.isOffered(track("library-1"), provider: .appleMusic), "no catalog match hides it")

        await fake.set(access: .unavailable)
        await queue.refreshAccess()
        check(!queue.isOffered(track("1"), provider: .appleMusic), "no subscription hides it")
    }

    func testEnqueueReportsPlacement() async {
        let fake = FakeQueue()
        let queue = await queue(fake)
        let first = await queue.enqueue(track("7"))
        check(first == .done(.queued), "queued after what plays")
        await fake.set(placement: .playing)
        let second = await queue.enqueue(track("8"))
        check(second == .done(.playing), "nothing loaded plays it")
        let queued = await fake.queued
        check(queued == ["7", "8"], "catalog ids passed through")
    }

    func testRefusedPermissionStopsOffering() async {
        let fake = FakeQueue()
        let queue = await queue(fake)
        await fake.set(failure: MusicCatalogError.notAuthorized("no"))
        let outcome = await queue.enqueue(track("1"))
        check(outcome == .failed("no"), "failure reported")
        check(queue.access == .unavailable, "stops offering")
    }

    func testNotInCatalog() async {
        let fake = FakeQueue()
        let queue = await queue(fake)
        await fake.set(failure: MusicQueueNotInCatalog())
        let outcome = await queue.enqueue(track("1"))
        check(outcome == .notMatched, "missing song is not a failure")
        check(outcome.message(for: track("1"))?.isError == true, "but says so")
    }

    func testMessagesHaveNoEmDash() {
        let song = track("1")
        let outcomes: [AppleMusicQueue.Outcome] = [.done(.queued), .done(.playing), .notMatched]
        for outcome in outcomes {
            check(outcome.message(for: song)?.text.contains("\u{2014}") == false, "no em dash")
        }
        check(AppleMusicQueue.Outcome.busy.message(for: song) == nil, "busy is silent")
    }
}
