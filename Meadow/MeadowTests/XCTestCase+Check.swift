import XCTest

extension XCTestCase {
    /// One named assertion, the way the old standalone `*Checks` read: the
    /// name is the rule in words, so a failure says which rule broke.
    func check(_ condition: @autoclosure () -> Bool, _ name: String,
               file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(condition(), name, file: file, line: line)
    }
}
