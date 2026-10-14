import XCTest
@testable import Meadow

/// "I'm 13 or older" is required to make an account.
final class AgeConfirmationTests: XCTestCase {

    private func complete(age: Bool = true, terms: Bool = true, valid: Bool = true,
                          taken: Bool = false, password: Int = 8) -> Bool {
        AgeConfirmation.accountStepIsComplete(emailIsValid: valid, emailIsTaken: taken, passwordLength: password,
                                              acceptedTerms: terms, confirmedAge: age)
    }

    func testAccountNeedsTheAgeConfirmed() {
        XCTAssertTrue(complete())
        XCTAssertFalse(complete(age: false), "no account without the age confirmed")
        XCTAssertFalse(complete(terms: false))
        XCTAssertFalse(complete(valid: false))
        XCTAssertFalse(complete(taken: true))
        XCTAssertFalse(complete(password: 7))
    }

    func testConfirmationTimeIsKept() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "age-\(UUID())"))
        XCTAssertNil(AgeConfirmation.confirmedAt(in: defaults))
        let when = Date(timeIntervalSince1970: 1_800_000_000)
        AgeConfirmation.record(at: when, in: defaults)
        XCTAssertEqual(AgeConfirmation.confirmedAt(in: defaults), when)
    }
}
