import XCTest
@testable import Meadow

/// The Explore camera that survives a relaunch: kept as set, clamped when bad.
final class SavedMapCameraTests: XCTestCase {

    func testClamping() {
        let tilt = SavedMapCamera(pitch: 30, heading: 45, distance: 1200)
        check(tilt.clamped == tilt, "a usable camera is kept exactly")
        check(SavedMapCamera(pitch: 120, heading: 0, distance: 900).clamped.pitch == 85, "pitch capped")
        check(SavedMapCamera(pitch: -5, heading: 0, distance: 900).clamped.pitch == 0, "negative pitch floored")
        check(SavedMapCamera(pitch: 0, heading: -90, distance: 900).clamped.heading == 270, "heading wrapped")
        check(SavedMapCamera(pitch: 0, heading: 0, distance: 1).clamped.distance == 100, "zoom floored")
        check(SavedMapCamera(pitch: .nan, heading: .infinity, distance: .nan).clamped == .standard,
              "non-finite values fall back")
    }

    func testSettingsRoundTripAndOldSettings() throws {
        var settings = AppModel.Settings()
        settings.mapCamera = SavedMapCamera(pitch: 25, heading: 10, distance: 700)
        let decoded = try JSONDecoder().decode(AppModel.Settings.self, from: JSONEncoder().encode(settings))
        check(decoded.mapCamera == settings.mapCamera, "camera survives a relaunch")
        let old = try JSONDecoder().decode(AppModel.Settings.self, from: Data(#"{"hasOnboarded":true}"#.utf8))
        check(old.mapCamera == nil, "settings from before this field still decode")
    }
}
