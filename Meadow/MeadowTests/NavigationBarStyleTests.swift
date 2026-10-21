import XCTest
@testable import Meadow

/// The navigation bar style survives a relaunch, an unknown value falls back
/// to the separate button, and each style lays the bar out in the right order.
final class NavigationBarStyleTests: XCTestCase {

    private func decode(_ json: String) throws -> AppModel.Settings {
        try JSONDecoder().decode(AppModel.Settings.self, from: Data(json.utf8))
    }

    func testDefaultsToSeparateButton() throws {
        XCTAssertEqual(AppModel.Settings().navigationBarStyle, .separate)
        let old = try decode(#"{"hasOnboarded":true}"#)
        XCTAssertEqual(old.navigationBarStyle, .separate, "settings from before the option keep today's bar")
        XCTAssertTrue(old.hasOnboarded)
    }

    func testRoundTripsThroughStorage() throws {
        var settings = AppModel.Settings()
        settings.hasOnboarded = true
        settings.navigationBarStyle = .inBar
        let data = try JSONEncoder().encode(settings)
        let restored = try JSONDecoder().decode(AppModel.Settings.self, from: data)
        XCTAssertEqual(restored.navigationBarStyle, .inBar)
        XCTAssertTrue(restored.hasOnboarded)
    }

    func testUnknownValueFallsBackWithoutResettingTheRest() throws {
        let unknown = try decode(#"{"hasOnboarded":true,"navigationBarStyle":"floating"}"#)
        XCTAssertEqual(unknown.navigationBarStyle, .separate)
        XCTAssertTrue(unknown.hasOnboarded)
    }

    func testSeparateStyleKeepsThePlantButtonLast() {
        XCTAssertEqual(NavigationBarStyle.separate.tabOrder, [.explore, .garden, .feed, .profile, .plant])
    }

    func testInBarStyleCentresThePlantButton() {
        let order = NavigationBarStyle.inBar.tabOrder
        XCTAssertEqual(order, [.explore, .garden, .plant, .feed, .profile])
        XCTAssertEqual(order.firstIndex(of: .plant), order.count / 2)
    }

    func testBothStylesHoldTheSameItems() {
        XCTAssertEqual(Set(NavigationBarStyle.separate.tabOrder), Set(NavigationBarStyle.inBar.tabOrder))
    }

    func testTitlesHaveNoDashes() {
        XCTAssertEqual(NavigationBarStyle.separate.title, "Separate plant button")
        XCTAssertEqual(NavigationBarStyle.inBar.title, "Plant button in the bar")
    }
}
