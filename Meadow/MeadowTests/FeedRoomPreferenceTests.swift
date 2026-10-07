import XCTest
@testable import Meadow

/// The feed's remembered room, and what happens to it when you are somewhere
/// else. "Everyone" is a separate flag (`ActivityFeed.showsEveryoneKey`) that
/// this choice never touches.
@MainActor
final class FeedRoomPreferenceTests: XCTestCase {

    private let kensington = Place(id: "area:toronto/kensington", name: "Kensington", level: .neighbourhood)
    private let downtown   = Place(id: "area:toronto/downtown", name: "Downtown", level: .district)
    private let toronto    = Place(id: "city:toronto", name: "Toronto", level: .city)
    private let gastown    = Place(id: "area:vancouver/gastown", name: "Gastown", level: .neighbourhood)
    private let vancouver  = Place(id: "city:vancouver", name: "Vancouver", level: .city)

    func testFirstLaunchTakesTheWidestRoom() {
        XCTAssertEqual(AppModel.homePlace(keeping: nil, in: [kensington, downtown, toronto]), toronto)
    }

    func testARoomYouAreStillInIsKept() {
        XCTAssertEqual(AppModel.homePlace(keeping: kensington, in: [kensington, downtown, toronto]), kensington)
    }

    func testMovingCityKeepsTheSameSizeOfRoom() {
        XCTAssertEqual(AppModel.homePlace(keeping: kensington, in: [gastown, vancouver]), gastown)
        XCTAssertEqual(AppModel.homePlace(keeping: toronto, in: [gastown, vancouver]), vancouver)
    }

    func testNoRoomOfThatSizeFallsBackToTheWidest() {
        XCTAssertEqual(AppModel.homePlace(keeping: downtown, in: [gastown, vancouver]), vancouver)
    }

    func testNothingResolvedKeepsWhatWasSaved() {
        XCTAssertEqual(AppModel.homePlace(keeping: kensington, in: []), kensington)
    }
}
