import XCTest
import AuthenticationServices
@testable import Meadow

/// What a person reads when sign-in or sign-up fails. Technical detail must
/// never reach the screen.
@MainActor
final class FriendlyErrorTests: XCTestCase {

    private func copy(_ error: Error, _ context: FriendlyError.Context = .signIn) -> String? {
        FriendlyError.copy(for: error, context: context)
    }

    func testCancellingShowsNothing() {
        XCTAssertNil(copy(ASAuthorizationError(.canceled), .appleSignIn))
        XCTAssertNil(copy(CancellationError()))
        XCTAssertNil(copy(URLError(.cancelled)))
    }

    func testAppleFailureIsWordedByMeadow() {
        XCTAssertEqual(copy(ASAuthorizationError(.failed), .appleSignIn), FriendlyError.appleFailed)
        XCTAssertEqual(copy(AuthError.http(status: 401, code: nil, detail: "bad token"), .appleSignIn),
                       FriendlyError.appleFailed)
    }

    func testNetworkProblems() {
        XCTAssertEqual(copy(URLError(.notConnectedToInternet)), FriendlyError.offline)
        XCTAssertEqual(copy(URLError(.networkConnectionLost)), FriendlyError.offline)
        XCTAssertEqual(copy(URLError(.timedOut)), FriendlyError.timedOut)
        XCTAssertEqual(copy(URLError(.cannotFindHost)), FriendlyError.serverTrouble)
        XCTAssertEqual(copy(URLError(.secureConnectionFailed)), FriendlyError.serverTrouble)
    }

    func testServerStatuses() {
        XCTAssertEqual(copy(AuthError.http(status: 503, code: nil, detail: "")), FriendlyError.serverTrouble)
        XCTAssertEqual(copy(AuthError.http(status: 429, code: nil, detail: "")), FriendlyError.tooManyTries)
        XCTAssertEqual(copy(AuthError.server("The server didn't return a session token.")),
                       FriendlyError.serverTrouble)
        // The reported case: a 401 from something between the phone and Meadow.
        XCTAssertEqual(copy(AuthError.http(status: 401, code: nil, detail: "cannot access server"), .signUp),
                       FriendlyError.serverTrouble)
    }

    func testCredentials() {
        XCTAssertEqual(copy(AuthError.http(status: 401, code: "INVALID_EMAIL_OR_PASSWORD", detail: "Invalid email or password")),
                       FriendlyError.wrongCredentials)
        XCTAssertEqual(copy(AuthError.http(status: 401, code: nil, detail: "")), FriendlyError.wrongCredentials)
        XCTAssertEqual(copy(AuthError.http(status: 403, code: "EMAIL_NOT_VERIFIED", detail: "Email not verified")),
                       FriendlyError.needsVerification)
    }

    func testSignUpRefusals() {
        let exists = AuthError.http(status: 422, code: "USER_ALREADY_EXISTS_USE_ANOTHER_EMAIL", detail: "User already exists")
        XCTAssertEqual(copy(exists, .signUp), FriendlyError.alreadyRegistered)
        XCTAssertTrue(BetterAuthClient.isAlreadyRegistered(exists))
        XCTAssertEqual(copy(AuthError.emailBlocked, .signUp), AuthError.emailBlockedMessage)
        XCTAssertEqual(copy(BackendError.constraint(code: "23505", message: "duplicate key"), .signUp),
                       FriendlyError.handleTaken)
        let badSong = BackendError.constraint(code: "MW006", message: "That song link is not from Apple Music.")
        XCTAssertEqual(copy(badSong, .signUp), FriendlyError.songRejected)
    }

    func testRawDetailNeverShown() {
        let error = AuthError.http(status: 400, code: "WEIRD", detail: "Missing or null origin (HTTP 400 from api via nginx)")
        for context in [FriendlyError.Context.signIn, .signUp, .appleSignIn, .passwordReset, .resendVerification] {
            let text = copy(error, context) ?? ""
            XCTAssertFalse(text.contains("HTTP"))
            XCTAssertFalse(text.contains("origin"))
        }
        XCTAssertFalse(error.localizedDescription.contains("HTTP"))
        XCTAssertEqual(copy(BackendError.network("permission denied for table profiles")), FriendlyError.serverTrouble)
        XCTAssertEqual(copy(NSError(domain: "x", code: 1)), FriendlyError.generic)
    }

    func testCopyVoice() {
        let all = [FriendlyError.offline, FriendlyError.timedOut, FriendlyError.serverTrouble, FriendlyError.wrongCredentials, FriendlyError.alreadyRegistered,
                   FriendlyError.needsVerification, FriendlyError.tooManyTries, FriendlyError.appleFailed,
                   FriendlyError.handleTaken, FriendlyError.notAvailable, FriendlyError.songRejected,
                   FriendlyError.generic]
        for line in all {
            XCTAssertFalse(line.contains("—"), line)
            XCTAssertFalse(line.contains(":"), line)
        }
    }
}
