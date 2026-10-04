import XCTest
@testable import Meadow

/// The one distance formatter (player chip, seed sheet, nearest seed). The
/// player's chip once read "5728.4…" with no unit for a seed far away.
final class DistanceTextTests: XCTestCase {

    private let english = Locale(identifier: "en_CA")

    private func text(_ metres: Double) -> String { DistanceText.format(metres, locale: english) }

    func testMetresUnderAKilometre() {
        XCTAssertEqual(text(0), "0 m")
        XCTAssertEqual(text(42.4), "42 m")
        XCTAssertEqual(text(999.4), "999 m")
        XCTAssertEqual(text(999.6), "1.0 km", "rounds up into kilometres, never \"1000 m\"")
    }

    func testOneDecimalUnderTenKilometres() {
        XCTAssertEqual(text(1_000), "1.0 km")
        XCTAssertEqual(text(2_449), "2.4 km")
        XCTAssertEqual(text(9_940), "9.9 km")
        XCTAssertEqual(text(9_960), "10 km", "rounded first, so never \"10.0 km\"")
    }

    func testWholeGroupedKilometresBeyond() {
        XCTAssertEqual(text(12_600), "13 km")
        XCTAssertEqual(text(5_728_400), "5,728 km", "the bug: a far seed keeps its unit and is grouped")
        XCTAssertEqual(DistanceText.format(5_728_400, locale: Locale(identifier: "de_DE")), "5.728 km")
    }

    func testNonsenseInputReadsAsZero() {
        XCTAssertEqual(text(-5), "0 m")
        XCTAssertEqual(text(.nan), "0 m")
        XCTAssertEqual(text(.infinity), "0 m")
    }

    func testWalkLabelUsesTheFormatter() {
        XCTAssertEqual((5_728_400 as Double).walkLabel, DistanceText.format(5_728_400))
    }
}
