import XCTest
@testable import Meadow

final class SeedReplyPromptTests: XCTestCase {
    private let planter = UUID()

    func testAVisitorToASeedWithANoteIsReplyingToIt() {
        XCTAssertEqual(SeedReplyPrompt.composer(seed: seed(message: "Walk home song"), viewer: UUID()),
                       SeedReplyPrompt.replyToNote)
    }

    func testThePlanterIsNotReplyingToThemselves() {
        XCTAssertEqual(SeedReplyPrompt.composer(seed: seed(message: "Walk home song"), viewer: planter),
                       SeedReplyPrompt.comment)
    }

    func testNoNoteOrABlankOneIsAPlainComment() {
        XCTAssertEqual(SeedReplyPrompt.composer(seed: seed(message: nil), viewer: UUID()), SeedReplyPrompt.comment)
        XCTAssertEqual(SeedReplyPrompt.composer(seed: seed(message: " \n"), viewer: UUID()), SeedReplyPrompt.comment)
    }

    func testSignedOutViewerIsNotThePlanter() {
        XCTAssertEqual(SeedReplyPrompt.composer(seed: seed(message: "Hi"), viewer: nil), SeedReplyPrompt.replyToNote)
    }

    private func seed(message: String?) -> Seed {
        Seed(id: UUID(), planterID: planter, track: MockFixtures.fallbackTrack(for: MockFixtures.nearbyBlueprints[0]),
             message: message, latitude: 43.66, longitude: -79.38,
             createdAt: .now, expiresAt: .now.addingTimeInterval(86_400),
             pickUpCount: 0, likeCount: 0, placeName: nil)
    }
}
