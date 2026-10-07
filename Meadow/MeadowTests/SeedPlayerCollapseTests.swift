import XCTest
@testable import Meadow

@MainActor
final class SeedPlayerCollapseTests: XCTestCase {
    func testCollapsesLargerDetentsToPill() {
        for detent in [SeedPlayer.Detent.card, .full, .expanded] {
            let player = SeedPlayer()
            player.set(detent)
            player.collapseToPill()
            XCTAssertEqual(player.detent, .pill)
        }
    }

    func testLeavesHiddenAndPillAlone() {
        let player = SeedPlayer()
        player.collapseToPill()
        XCTAssertEqual(player.detent, .hidden)
        player.showPill()
        player.collapseToPill()
        XCTAssertEqual(player.detent, .pill)
    }
}
