import XCTest
@testable import Meadow

/// What a followed friend's seed looks like to the client once the server
/// (059) sends its song: showable in feeds and threads, but still unrevealed,
/// so the map and collecting are exactly as before. Old servers send the
/// withheld stand-in, which stays a mystery.
final class FollowedSeedVisibilityTests: XCTestCase {
    private func seed(withheld: Bool, revealed: Bool = false) -> Seed {
        let track = withheld ? MusicTrack.withheld
            : MusicTrack(provider: .previewCatalog, providerTrackID: "t1", title: "Song", artistName: "Artist")
        var s = Seed(id: UUID(), planterID: UUID(), track: track, message: nil, latitude: 1, longitude: 1,
                     createdAt: .now, expiresAt: .now.addingTimeInterval(3600),
                     pickUpCount: 0, likeCount: 0, commentCount: 0)
        s.isRevealedToMe = revealed
        return s
    }

    func testFollowedSeedShowsSongButIsNotRevealed() {
        let s = seed(withheld: false)
        check(!s.isTrackWithheld, "the feed pill shows the song")
        check(s.visibility(viewer: UUID()) == .mystery, "reveal state used for collecting is unchanged")
    }

    func testOldServerStillMystery() {
        check(seed(withheld: true).isTrackWithheld, "a withheld copy keeps the mystery pill")
    }

    func testRevealedSeedUnchanged() {
        check(seed(withheld: false, revealed: true).visibility(viewer: UUID()) == .revealed, "revealed stays revealed")
    }
}
