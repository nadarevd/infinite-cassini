import XCTest
@testable import Meadow

/// The profile's tab strip over a sheet: glass at a partial detent, opaque at
/// the full one and on a page.
final class ProfileSheetLookTests: XCTestCase {
    func testAPageIsAlwaysOpaque() {
        XCTAssertEqual(ProfileScroll.translucency(sheetTop: 0, isInSheet: false), 0)
        XCTAssertEqual(ProfileScroll.translucency(sheetTop: 500, isInSheet: false), 0)
    }

    func testAFullHeightSheetIsOpaque() {
        XCTAssertEqual(ProfileScroll.translucency(sheetTop: 62, isInSheet: true), 0)
    }

    func testAHalfHeightSheetShowsItsGlass() {
        XCTAssertEqual(ProfileScroll.translucency(sheetTop: 450, isInSheet: true), 1)
    }

    func testDraggingBetweenDetentsFadesRatherThanPops() {
        let values = stride(from: CGFloat(100), through: 260, by: 10)
            .map { ProfileScroll.translucency(sheetTop: $0, isInSheet: true) }
        XCTAssertEqual(values, values.sorted(), "never goes back the other way")
        XCTAssertTrue(values.contains { $0 > 0 && $0 < 1 }, "passes through in-between values")
        for (a, b) in zip(values, values.dropFirst()) {
            XCTAssertLessThanOrEqual(b - a, 0.2, "no step bigger than a fifth per 10pt")
        }
    }
}
