import XCTest
@testable import Meadow

/// The tinted pill: off unless chosen, and never at the cost of its text.
final class PillTintTests: XCTestCase {
    func testTheSettingIsOnByDefault() {
        XCTAssertTrue(AppModel.Settings().tintedPill)
        XCTAssertNil(AppModel.Settings().tintedPillChoice, "nobody has chosen yet")
    }

    func testSettingsSavedBeforeItExistedDecodeWithItOn() throws {
        let json = #"{"hasOnboarded": true, "autoCollectEnabled": false}"#
        let settings = try JSONDecoder().decode(AppModel.Settings.self, from: Data(json.utf8))
        XCTAssertTrue(settings.tintedPill)
        XCTAssertTrue(settings.hasOnboarded, "the rest still decodes")
    }

    func testTheOldDefaultOffIsNotTakenAsAChoice() throws {
        // Early 1.2.4 builds wrote the old default for everyone.
        let json = #"{"tintedPill": false}"#
        let settings = try JSONDecoder().decode(AppModel.Settings.self, from: Data(json.utf8))
        XCTAssertTrue(settings.tintedPill)
    }

    func testAChoiceOffIsKept() throws {
        var settings = AppModel.Settings()
        settings.tintedPill = false
        let reloaded = try JSONDecoder().decode(AppModel.Settings.self,
                                                from: JSONEncoder().encode(settings))
        XCTAssertFalse(reloaded.tintedPill)
        XCTAssertEqual(reloaded.tintedPillChoice, false)
    }

    func testNeverSetIsNotSaved() throws {
        let saved = try JSONEncoder().encode(AppModel.Settings())
        XCTAssertFalse(String(decoding: saved, as: UTF8.self).contains("tintedPill"),
                       "nil is left out, so a later default change still reaches this person")
    }

    func testNoColoursMeansThePlainPill() {
        XCTAssertNil(PillTint(colors: [], isDark: false))
    }

    func testTheTextKeepsItsContrastOverAnyCover() {
        let covers: [PillTint.RGB] = [
            .init(0, 0, 0), .init(1, 1, 1), .init(1, 0.9, 0.2), .init(0.1, 0.1, 0.6),
            .init(0.9, 0.1, 0.1), .init(0.5, 0.5, 0.5), .init(0.2, 0.9, 0.9),
        ]
        for isDark in [false, true] {
            for cover in covers {
                guard let tint = PillTint(colors: [cover], isDark: isDark) else { continue }
                let shown = PillTint.over(PillTint.glass(isDark: isDark), cover, tint.opacity)
                let contrast = PillTint.contrast(PillTint.luminance(shown), isDark ? 1 : 0)
                XCTAssertGreaterThanOrEqual(contrast, PillTint.minimumContrast, "\(cover) dark: \(isDark)")
            }
        }
    }

    func testACoverThatAgreesWithTheAppearanceTintsMoreThanOneThatFightsIt() throws {
        let white = PillTint.RGB(1, 1, 1), black = PillTint.RGB(0, 0, 0)
        let darkOverDark = try XCTUnwrap(PillTint(colors: [black], isDark: true))
        let paleOverDark = try XCTUnwrap(PillTint(colors: [white], isDark: true))
        XCTAssertEqual(darkOverDark.opacity, PillTint.maximumOpacity, accuracy: 0.001)
        XCTAssertLessThan(paleOverDark.opacity, darkOverDark.opacity)
    }

    func testAtMostThreeStopsAndAtLeastTwo() throws {
        let colors = (0..<5).map { PillTint.RGB(Double($0) / 5, 0.3, 0.3) }
        XCTAssertEqual(try XCTUnwrap(PillTint(colors: colors, isDark: true)).stops.count, 3)
        XCTAssertEqual(try XCTUnwrap(PillTint(colors: [colors[0]], isDark: true)).stops.count, 2,
                       "a gradient needs two stops")
    }
}
