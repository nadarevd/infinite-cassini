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

    // MARK: What a comment answers (MEAD-002, 058)

    func testAVisitorsCommentAnswersTheNote() {
        XCTAssertEqual(SeedReplyPrompt.reply(seed: seed(message: "Hi"), viewer: UUID(), answering: nil),
                       .note(planter: planter))
    }

    func testThePlantersOwnCommentAnswersNobody() {
        XCTAssertNil(SeedReplyPrompt.reply(seed: seed(message: "Hi"), viewer: planter, answering: nil))
    }

    func testNoNoteIsAPlainComment() {
        XCTAssertNil(SeedReplyPrompt.reply(seed: seed(message: nil), viewer: UUID(), answering: nil))
    }

    func testATappedReplyWinsOverTheNote() {
        let parent = comment(by: UUID())
        XCTAssertEqual(SeedReplyPrompt.reply(seed: seed(message: "Hi"), viewer: planter, answering: .comment(parent)),
                       .comment(parent))
    }

    func testRepliedIsANotificationKindReadUnderItsPost() {
        XCTAssertEqual(MeadowNotification.Kind(key: "replied"), .replied)
        XCTAssertEqual(MeadowNotification.Kind.replied.key, "replied")
        XCTAssertTrue(MeadowNotification.Kind.replied.isConversation)
        XCTAssertTrue(MeadowNotification.Kind.commented.isConversation)
        XCTAssertFalse(MeadowNotification.Kind.liked.isConversation)
    }

    @MainActor
    func testDemoBackendRecordsWhoAReplyAnswers() async throws {
        let backend = MockBackend()
        let thread = UUID()
        let first = try await backend.addComment("love this", to: thread, replyingTo: nil)
        XCTAssertNil(first.replyToUserID)
        let answer = try await backend.addComment("thank you", to: thread, replyingTo: .comment(first))
        XCTAssertEqual(answer.replyToCommentID, first.id)
        XCTAssertEqual(answer.replyToUserID, first.authorID)
        XCTAssertEqual(answer.replyToHandle, first.authorHandle)
    }

    func testOldSavedCommentsDecodeWithoutReplyFields() throws {
        let json = #"{"id":"\#(UUID().uuidString)","seedID":"\#(UUID().uuidString)","authorID":"\#(UUID().uuidString)"}"#
        let decoded = try JSONDecoder().decode(SeedComment.self, from: Data(json.utf8))
        XCTAssertNil(decoded.replyToCommentID)
        XCTAssertNil(decoded.replyToHandle)
    }

    private func comment(by author: UUID) -> SeedComment {
        SeedComment(id: UUID(), seedID: UUID(), authorID: author, authorHandle: "ana",
                    authorDisplayName: "Ana", authorAvatarURL: nil, text: "hi", createdAt: .now)
    }

    private func seed(message: String?) -> Seed {
        Seed(id: UUID(), planterID: planter, track: MockFixtures.fallbackTrack(for: MockFixtures.nearbyBlueprints[0]),
             message: message, latitude: 43.66, longitude: -79.38,
             createdAt: .now, expiresAt: .now.addingTimeInterval(86_400),
             pickUpCount: 0, likeCount: 0, placeName: nil)
    }
}
