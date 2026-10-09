import SwiftUI
import XCTest
@testable import Meadow

/// The custom map look and its tint survive a relaunch, and a value this build
/// does not know falls back instead of wiping the rest of the settings.
final class MapTintTests: XCTestCase {

    private func decode(_ json: String) throws -> AppModel.Settings {
        try JSONDecoder().decode(AppModel.Settings.self, from: Data(json.utf8))
    }

    func testCustomLookAndTintDecode() throws {
        let saved = try decode(#"{"hasOnboarded":true,"mapLook":"custom","mapTint":3}"#)
        check(saved.mapLook == .custom, "custom look decodes")
        check(saved.mapTint == .lavender, "tint index 3 is lavender")
        check(saved.hasOnboarded, "the rest of the settings survive")
    }

    func testUnknownValuesFallBack() throws {
        let old = try decode(#"{"hasOnboarded":true,"mapLook":"meadow"}"#)
        check(old.mapLook == .meadow && old.mapTint == .sage, "settings from before the tint still decode")
        let unknown = try decode(#"{"hasOnboarded":true,"mapLook":"neon","mapTint":9}"#)
        check(unknown.mapLook == .meadow, "an unknown look falls back to Simplified")
        check(unknown.mapTint == .sage, "an out-of-range tint falls back to the first swatch")
        let wrongType = try decode(#"{"mapTint":"blue"}"#)
        check(wrongType.mapTint == .sage, "a tint of the wrong type falls back")
        check(unknown.hasOnboarded, "a bad map value does not reset the rest")
    }

    func testSwatchFollowsColorScheme() {
        check(MapLook.meadow.title == "Simplified", "meadow is shown as Simplified")
        check(MapTint.sage.name(in: .light) == "Sage" && MapTint.sage.name(in: .dark) == "Pine",
              "one index names a light and a dark swatch")
        check(MapTint.washOpacity(in: .dark) > MapTint.washOpacity(in: .light),
              "the dark wash is stronger, or it vanishes on a dark map")
        let env = EnvironmentValues()
        for tint in MapTint.allCases {
            let dark = tint.color(in: .dark).resolve(in: env), chip = tint.chip(in: .dark).resolve(in: env)
            check(chip.red + chip.green + chip.blue > dark.red + dark.green + dark.blue,
                  "\(tint.name(in: .dark)) chip is lighter than its wash, so it shows on a dark menu")
            check(tint.chip(in: .light).resolve(in: env) == tint.color(in: .light).resolve(in: env),
                  "\(tint.name(in: .light)) chip is the wash colour itself")
        }
        check(MapTint.world.first?.longitude == -180 && MapTint.world.contains { $0.longitude == 180 },
              "the wash spans the whole world")
    }

    func testCustomLook() {
        check(MapLook.custom.title == "Custom" && MapLook.custom.symbol == "paintpalette.fill",
              "custom has its own name and symbol")
        _ = MapLook.custom.style(elevation: .realistic) // MapStyle is not Equatable; runs the muted branch
    }

    /// Umber, Plum and Rosewood once greyed into one brown on the dark menu.
    func testDarkChipsAreEasyToTellApart() {
        let chips = MapTint.allCases.map { $0.chip(in: .dark).resolve(in: EnvironmentValues()) }
        for (index, first) in chips.enumerated() {
            for second in chips[(index + 1)...] {
                let distance = hypot(hypot(first.red - second.red, first.green - second.green),
                                     first.blue - second.blue)
                check(distance > 0.05, "every pair of dark chips is easy to tell apart")
            }
        }
    }
}
