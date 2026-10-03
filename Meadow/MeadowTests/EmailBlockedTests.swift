import XCTest
@testable import Meadow

/// Tests for an address the server refuses for sign-up. The sentence is the
/// product's, so it is pinned word for word.
final class EmailBlockedTests: XCTestCase {

    func testStatusAnswers() {
        XCTAssertEqual(EmailStatus.from(available: true, method: nil), .available)
        XCTAssertEqual(EmailStatus.from(available: false, method: "blocked"), .taken(.blocked))
        XCTAssertEqual(EmailStatus.from(available: false, method: "apple"), .taken(.apple))
        XCTAssertEqual(EmailStatus.from(available: false, method: "email"), .taken(.email))
    }

    func testUnknownMethodDoesNotBreakTheCheck() {
        XCTAssertEqual(EmailStatus.from(available: false, method: "carrier-pigeon"), .taken(.email))
        XCTAssertEqual(EmailStatus.from(available: false, method: nil), .taken(.email))
    }

    func testSignUpRefusalIsWordedByMeadow() {
        let error = AuthError.known(code: "EMAIL_BLOCKED")
        XCTAssertEqual(error?.errorDescription, "This email can't be used to create an account.")
        XCTAssertNil(AuthError.known(code: "USER_ALREADY_EXISTS"))
        XCTAssertNil(AuthError.known(code: nil))
    }
}
