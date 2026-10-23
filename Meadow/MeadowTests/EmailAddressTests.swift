import XCTest
@testable import Meadow

/// The sign-up email check, which must accept exactly what the server's
/// `z.email()` accepts.
final class EmailAddressTests: XCTestCase {

    func testValidAddresses() {
        for address in ["boydeku@gmail.com", "a.b-c_d+tag@example.co.uk", "o'neil.x@mail-host.io",
                        "UPPER@EXAMPLE.COM", "x@y.zz", "  padded@example.com\n", "1@2.museum"] {
            check(EmailAddress.isValid(address), "accepts \(address)")
        }
    }

    func testInvalidAddresses() {
        for address in ["big@boydeku@gmail.com",   // the owner's example: two @
                        "", "plain", "@example.com", "user@", "user@example",
                        "user@example.c", "user@example.123", ".user@example.com",
                        "us..er@example.com", "user.@example.com", "user'@example.com",
                        "user@-example.com", "user@example..com", "user@.example.com",
                        "us er@example.com", "user@exa mple.com", "üser@example.com",
                        "user@example.com.", "user@exämple.com"] {
            check(!EmailAddress.isValid(address), "rejects \(address)")
        }
    }

    func testServerRefusalIsWordedByMeadow() {
        let error = AuthError.known(code: "VALIDATION_ERROR", message: "[body.email] invalid email address")
        XCTAssertEqual(error?.errorDescription, "Enter a valid email address.")
        XCTAssertEqual(AuthError.known(code: "INVALID_EMAIL")?.errorDescription, "Enter a valid email address.")
        XCTAssertNil(AuthError.known(code: "VALIDATION_ERROR", message: "[body.password] too short"))
    }

    func testWrongPasswordIsNotABadAddress() {
        XCTAssertNil(AuthError.known(code: "INVALID_EMAIL_OR_PASSWORD", message: "Invalid email or password"))
        XCTAssertNil(AuthError.known(code: nil, message: "Invalid email or password"))
        let error = AuthError.http(status: 401, code: "INVALID_EMAIL_OR_PASSWORD", detail: "Invalid email or password")
        XCTAssertEqual(FriendlyError.message(for: error, context: .signIn), FriendlyError.wrongCredentials)
    }
}
