import XCTest
@testable import Meadow

/// The profile header's wrapping line.
final class FlowLayoutTests: XCTestCase {

    private func frames(_ widths: [CGFloat], maxWidth: CGFloat) -> [CGRect] {
        FlowLayout.frames(for: widths.map { CGSize(width: $0, height: 20) }, maxWidth: maxWidth,
                          spacing: 10, lineSpacing: 4)
    }

    func testFitsOnOneLine() {
        XCTAssertEqual(frames([100, 80, 60], maxWidth: 300).map(\.minX), [0, 110, 200])
        XCTAssertEqual(Set(frames([100, 80, 60], maxWidth: 300).map(\.minY)), [0])
    }

    func testWrapsWhenTheNextDoesNotFit() {
        let placed = frames([100, 80, 120], maxWidth: 300)
        XCTAssertEqual(placed[2].origin, CGPoint(x: 0, y: 24))
    }

    func testTooWideChildIsClampedToTheLine() {
        let placed = frames([500, 50], maxWidth: 300)
        XCTAssertEqual(placed[0], CGRect(x: 0, y: 0, width: 300, height: 20))
        XCTAssertEqual(placed[1].origin, CGPoint(x: 0, y: 24))
    }

    func testEmpty() {
        XCTAssertEqual(frames([], maxWidth: 300), [])
    }
}
