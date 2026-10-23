import XCTest
@testable import Meadow

/// A burst of auto-collects is one toast, not one per seed.
final class CollectReceiptTests: XCTestCase {

    func testNothingCollectedSaysNothing() {
        XCTAssertNil(CollectReceipt.toastText(titles: [], firstPass: false))
        XCTAssertNil(CollectReceipt.toastText(titles: [], firstPass: true))
    }

    func testSinglePickupOnAWalkKeepsItsSong() {
        XCTAssertEqual(CollectReceipt.toastText(titles: ["Harvest Moon"], firstPass: false),
                       "Collected “Harvest Moon” 🎶")
    }

    func testBurstFoldsIntoACount() {
        let titles = (1...12).map { "Song \($0)" }
        XCTAssertEqual(CollectReceipt.toastText(titles: titles, firstPass: false), "Collected 12 seeds nearby")
        XCTAssertEqual(CollectReceipt.toastText(titles: titles, firstPass: true), "Collected 12 seeds nearby")
    }

    func testFirstPassNeverNamesSongsOneByOne() {
        XCTAssertEqual(CollectReceipt.toastText(titles: ["Harvest Moon"], firstPass: true), "Collected 1 seed nearby")
    }
}
