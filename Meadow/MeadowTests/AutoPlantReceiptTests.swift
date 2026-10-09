import XCTest
@testable import Meadow

/// What an auto-plant says. Every plant is announced, so these words are
/// the feature as much as the planting is.
final class AutoPlantReceiptTests: XCTestCase {

    func testToastKeepsHereVisible() {
        check(AutoPlantReceipt.toastText(title: "Dreams") == "Planted “Dreams” here", "a short title is whole")
        let exact = String(repeating: "a", count: 24)
        check(AutoPlantReceipt.toastText(title: exact) == "Planted “\(exact)” here", "24 characters still fit")
        check(AutoPlantReceipt.toastText(title: "Instant Crush (feat. Julian Casablancas)")
              == "Planted “Instant Crush (feat. Ju…” here", "a long title is cut inside the quotes")
        check(AutoPlantReceipt.toastText(title: "Twenty two characters  and more")
              == "Planted “Twenty two characters…” here", "no space is left before the ellipsis")
    }

    func testSingleNotice() {
        check(AutoPlantReceipt.notice(title: "Dreams", artist: "Fleetwood Mac", place: "Trinity Bellwoods")
              == .init(title: "Planted “Dreams”", body: "Fleetwood Mac, at Trinity Bellwoods"), "with a place")
        check(AutoPlantReceipt.notice(title: "Dreams", artist: "Fleetwood Mac", place: nil).body == "Fleetwood Mac",
              "without one")
    }

    func testGroupingFromThree() {
        check(AutoPlantReceipt.groupedNotice(titles: ["A", "B"]) == nil, "two plants stay separate")
        check(AutoPlantReceipt.groupedNotice(titles: ["Dreams", "Let It Happen", "Runaway"])
              == .init(title: "Planted 3 songs on your walk", body: "“Dreams”, “Let It Happen” and 1 more"),
              "three fold into one")
        check(AutoPlantReceipt.groupedNotice(titles: ["A", "B", "C", "D", "E"])?.body == "“A”, “B” and 3 more",
              "the count covers the rest")
    }

    func testUndone() {
        check(AutoPlantReceipt.undoneNotice(title: "Let It Happen").title == "Removed “Let It Happen”",
              "the confirmation names the song")
    }
}
