import XCTest
@testable import Meadow

/// Where a released drag lands, and the panel's frame at each resting size.
@MainActor
final class SeedPlayerTravelTests: XCTestCase {
    private typealias Stop = SeedPlayer.Stop

    private let pill = Stop(detent: .pill, height: 40)
    private let card = Stop(detent: .card, height: 186)
    private let page = Stop(detent: .page, height: 874)

    private func settle(_ from: SeedPlayer.Detent, height: CGFloat, velocity: CGFloat = 0,
                        stops: [Stop]) -> SeedPlayer.Detent {
        SeedPlayer.settle(from: from, height: height, velocity: velocity, stops: stops)
    }

    func testFlickUpGoesOneSize() {
        check(settle(.pill, height: 60, velocity: -400, stops: [pill, card, page]) == .card, "pill → card")
        check(settle(.card, height: 200, velocity: -400, stops: [pill, card, page]) == .page, "card → page")
        check(settle(.card, height: 200, velocity: -400, stops: [pill, card]) == .card,
              "no page (unplanted song): the card stays")
        check(settle(.page, height: 874, velocity: -400, stops: [pill, card, page]) == .page, "page is the top")
    }

    func testFlickDownGoesOneSize() {
        check(settle(.page, height: 800, velocity: 400, stops: [pill, card, page]) == .card, "page → card")
        check(settle(.card, height: 170, velocity: 400, stops: [pill, card, page]) == .pill, "card → pill")
        check(settle(.card, height: 170, velocity: 400, stops: [card, page]) == .hidden,
              "no music under the card: it closes")
    }

    func testSlowReleaseGoesToNearest() {
        check(settle(.card, height: 500, stops: [pill, card, page]) == .card, "short of halfway stays")
        check(settle(.card, height: 560, stops: [pill, card, page]) == .page, "past halfway goes on")
        check(settle(.page, height: 300, stops: [pill, card, page]) == .card, "page pulled most of the way down")
    }

    func testDragPastLowestClosesOnlyWithoutMusic() {
        check(settle(.card, height: 140, stops: [card, page]) == .hidden, "40pt past a lone card closes")
        check(settle(.card, height: 150, stops: [card, page]) == .card, "less springs back")
        check(settle(.card, height: -100, stops: [pill, card, page]) == .pill,
              "with music the card never closes it: the pill does")
    }

    func testNearestWithNoStopsIsHidden() {
        XCTAssertEqual(SeedPlayer.nearest(to: 100, among: []), .hidden)
        XCTAssertEqual(SeedPlayer.nearest(to: 100, among: [pill, card]), .pill)
    }

    // MARK: - Frames

    private let screen = CGSize(width: 402, height: 874)

    func testCardCoversTheExpandedPill() {
        let slot = SeedPlayer.AccessorySlot(frame: CGRect(x: 21, y: 739, width: 360, height: 40), isInline: false)
        let travel = PlayerTravel(screen: screen, accessory: slot, tabBarInset: 88)
        XCTAssertEqual(travel.card.maxY, 779 + PlayerTravel.expandedBleed)
        XCTAssertEqual(travel.card.height, 186)
        XCTAssertEqual(travel.card.minX, PlayerTravel.sideMargin)
        XCTAssertEqual(travel.shape(height: 40).frame, slot.frame, "the pill's shape is the slot")
        XCTAssertEqual(travel.shape(height: 874).frame, CGRect(origin: .zero, size: screen))
    }

    func testCardSitsAboveTheMinimizedBar() {
        let slot = SeedPlayer.AccessorySlot(frame: CGRect(x: 84, y: 807, width: 234, height: 30), isInline: true)
        let travel = PlayerTravel(screen: screen, accessory: slot, tabBarInset: 88)
        XCTAssertEqual(travel.card.maxY, 807 - PlayerTravel.inlineBleed - PlayerTravel.gap)
    }

    func testCardWithoutPillSitsAboveTheBar() {
        let travel = PlayerTravel(screen: screen, accessory: nil, tabBarInset: 88)
        XCTAssertEqual(travel.card.maxY, 874 - 88 - PlayerTravel.gap)
    }

    func testTallerCardKeepsItsBottomEdge() {
        let slot = SeedPlayer.AccessorySlot(frame: CGRect(x: 21, y: 739, width: 360, height: 40), isInline: false)
        let travel = PlayerTravel(screen: screen, accessory: slot, tabBarInset: 88, cardHeight: 260)
        XCTAssertEqual(travel.card.height, 260, "accessibility text sizes grow the card")
        XCTAssertEqual(travel.card.maxY, 779 + PlayerTravel.expandedBleed, "upwards, over the same pill")
    }

    func testShapeBlendsCornersAndProgress() {
        let travel = PlayerTravel(screen: screen, accessory: nil, tabBarInset: 88)
        let card = travel.shape(height: 186)
        XCTAssertEqual(card.cornerRadius, PlayerTravel.cardCornerRadius)
        XCTAssertEqual(card.toCard, 1)
        XCTAssertEqual(card.toPage, 0)
        let halfway = travel.shape(height: (186 + 874) / 2)
        XCTAssertEqual(halfway.toPage, 0.5, accuracy: 0.001)
        XCTAssertEqual(halfway.frame.height, 530, accuracy: 0.001)
        XCTAssertEqual(travel.shape(height: 874).cornerRadius, PlayerTravel.screenCornerRadius)
        XCTAssertEqual(travel.shape(height: 50).cornerRadius, 25, "a capsule at the pill")
    }
}
