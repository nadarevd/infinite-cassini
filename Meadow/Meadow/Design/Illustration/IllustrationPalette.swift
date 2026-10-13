import SwiftUI
import UIKit

/// The colours of Meadow's illustrations, in light and dark.
///
/// Mirrors the `illustration/*` variables in the design file one to one, so a
/// colour changed there has exactly one place to change here.
enum IllustrationPalette {
    static let soil         = adaptive(dark: 0x4A3424, light: 0x8A6A4E)
    static let soilHighlight = adaptive(dark: 0x6B4A33, light: 0xA88566)
    static let stem         = adaptive(dark: 0x49C46D, light: 0x2E9E50)
    static let leaf         = adaptive(dark: 0x6EE891, light: 0x3CC566)
    static let leafShade    = adaptive(dark: 0x3BA95C, light: 0x2A9149)
    static let leafHighlight = adaptive(dark: 0xA8F7BE, light: 0x7FE29C)
    static let vein         = adaptive(dark: 0x2E8A4A, light: 0x238043)
    static let seed         = adaptive(dark: 0xC9A26B, light: 0xB98A4E)
    static let hillFar      = adaptive(dark: 0x16301F, light: 0xE3F2E5)
    static let hillBack     = adaptive(dark: 0x1D3B29, light: 0xD3ECD7)
    static let hillFront    = adaptive(dark: 0x24563A, light: 0xA9DDB3)
    static let grass        = adaptive(dark: 0x3E9E60, light: 0x5FB876)
    static let flower       = adaptive(dark: 0xEDE6CC, light: 0xFFFFFF)
    static let flowerCenter = adaptive(dark: 0xE5B64A, light: 0xE5A93A)
    static let blossom      = adaptive(dark: 0xF2A7B8, light: 0xF07E98)
    /// `marker/mystery-glyph`: the "?" on a mystery marker's soil face.
    static let mysteryGlyph = adaptive(dark: 0xECD0A0, light: 0xFAEED6)
    /// Not a variable in the design: the rustle tuft's contact shadow, used
    /// at 30% in both modes.
    static let groundShadow = Color(red: 5 / 255, green: 26 / 255, blue: 13 / 255)

    private static func adaptive(dark: UInt32, light: UInt32) -> Color {
        Color(UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255,
                  green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255,
                  alpha: 1)
    }
}
