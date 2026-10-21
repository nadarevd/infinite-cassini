import XCTest
@testable import Meadow

/// The social quests (sheepjet 054). The reward is for opening the link from
/// Meadow, never for following or joining (App Review 3.2.2).
@MainActor
final class SocialQuestTests: XCTestCase {

    func testRowsDecodeAndDropLinksTheAppWouldNotOpen() throws {
        let data = Data("""
        [{"id":"social-x","title":"Visit Meadow on X","detail":"Opens Meadow's page on X","symbol":"bubble.left",
          "url":"https://x.com/themeadowapp","xp":10,"claimed_at":null},
         {"id":"social-discord","title":"Visit the Meadow Discord","detail":"Opens the Meadow Discord",
          "symbol":"bubble.left","url":"https://discord.gg/abc","xp":10,"claimed_at":"2026-10-21T10:00:00Z"},
         {"id":"social-bad","title":"Bad","detail":"","symbol":"x","url":"https://evil.example/x","xp":10,"claimed_at":null},
         {"id":"social-http","title":"Http","detail":"","symbol":"x","url":"http://x.com/a","xp":10,"claimed_at":null}]
        """.utf8)
        let quests = try PostgRESTBackend.socialQuests(data)
        XCTAssertEqual(quests.map(\.id), ["social-x", "social-discord"])
        XCTAssertEqual(quests[0].url.absoluteString, "https://x.com/themeadowapp")
        XCTAssertFalse(quests[0].isDone)
        XCTAssertTrue(quests[1].isDone)
    }

    func testWordingNeverAsksToFollowOrJoin() {
        for quest in SocialQuest.demo {
            for text in [quest.title, quest.detail] {
                XCTAssertNil(text.range(of: "follow|join|forever|\u{2014}", options: [.regularExpression, .caseInsensitive]),
                             text)
            }
            XCTAssertEqual(quest.xp, 10)
        }
        XCTAssertEqual(SocialQuest.demo.map(\.title), ["Visit Meadow on X", "Visit the Meadow Discord"])
    }

    func testArtIsTheStylisedFamilies() {
        XCTAssertEqual(QuestMissionFamily(questID: "social-x"), .bird)
        XCTAssertEqual(QuestMissionFamily(questID: "social-discord"), .chat)
    }

    func testLedgerGrantsOnceOnly() {
        var ledger = QuestLedger()
        let quest = SocialQuest.demo[0]
        let first = ledger.open(quest)
        XCTAssertEqual(first.xpGained, 10)
        XCTAssertEqual(ledger.open(quest).xpGained, 0, "a second open grants nothing")
        XCTAssertEqual(ledger.xp, 10)
        XCTAssertEqual(ledger.progress().recentClaims.first?.title, "Visit Meadow on X")
    }

    func testCenterShowsOpensAndKeepsTheRowUntilNextOpen() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("social-\(UUID().uuidString).json")
        let backend = MockBackend(fileURL: file)
        let center = QuestCenter(backend: backend)
        await center.refresh(walkedToday: 0) { QuestActivity() }
        XCTAssertEqual(center.openSocial.map(\.id), ["social-x", "social-discord"])

        let x = try XCTUnwrap(center.openSocial.first)
        let message = await center.opened(x)
        XCTAssertNil(message)
        XCTAssertEqual(center.board?.progress.xp, 10)
        XCTAssertEqual(center.openSocial.first?.isDone, true, "kept with a grey check while the sheet is open")
        XCTAssertEqual(center.board?.progress.recentClaims.first?.questID, "social-x")

        center.sheetOpened()
        await center.refresh(walkedToday: 0) { QuestActivity() }
        XCTAssertEqual(center.openSocial.map(\.id), ["social-discord"], "done moves to Completed")
    }

    func testHiddenWithoutRewardsOrWithoutTheServer() {
        let board = QuestBoard(quests: [], progress: QuestProgress(), grantsRewards: false, syncedAt: .now,
                               social: SocialQuest.demo)
        let center = QuestCenter(backend: MockBackend(fileURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("social-\(UUID().uuidString).json")))
        #if DEBUG
        center.showFixture(board)
        XCTAssertTrue(center.openSocial.isEmpty, "a board that grants nothing names no XP")
        #endif
    }
}
