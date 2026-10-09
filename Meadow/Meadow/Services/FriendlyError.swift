import Foundation
import AuthenticationServices
import os

/// An error whose `errorDescription` was written for people, so it can be
/// shown as is. Everything else is translated by `FriendlyError`.
protocol HumanReadableError: LocalizedError {}

/// The one place a technical error becomes something a person reads on the
/// welcome, sign-in and sign-up screens.
///
/// Status codes, hosts and server wording stay in the log, where whoever
/// debugs it can find them; the screen gets a short sentence that says what
/// happened and what to do next.
enum FriendlyError {
    /// What the person was trying to do, because the same 401 means "wrong
    /// password" on sign-in and "try again" anywhere else.
    enum Context: String {
        case signIn, signUp, appleSignIn, passwordReset, resendVerification
    }

    static let offline = "You're offline. Check your connection and try again."
    static let timedOut = "That took too long. Check your connection and try again."
    static let serverTrouble = "Meadow is having trouble right now. Try again in a minute."
    static let wrongCredentials = "That email and password don't match. Try again or reset your password."
    static let alreadyRegistered = "There's already an account with this email. Try signing in instead."
    static let needsVerification = "Confirm your email first. We can send the link again."
    static let tooManyTries = "Too many tries. Wait a minute and try again."
    static let appleFailed = "Sign in with Apple didn't go through. Try again."
    static let handleTaken = "That handle was just taken. Go back and pick another."
    static let songRejected = "That song can't be used. Try another one."
    static let notAvailable = "Signing in isn't available in this version of Meadow."
    static let generic = "Something went wrong. Try again in a moment."

    private static let log = Logger(subsystem: "com.dnadarevic.Meadow", category: "auth-errors")

    /// The sentence to show, or `nil` when nothing should be shown at all
    /// (the person cancelled). Logs the technical detail either way.
    static func message(for error: Error, context: Context) -> String? {
        let text = copy(for: error, context: context)
        log.error("\(context.rawValue, privacy: .public) failed: \(String(reflecting: error), privacy: .private) -> \(text ?? "nothing shown", privacy: .public)")
        return text
    }

    /// The mapping itself, without logging, so it can be tested directly.
    static func copy(for error: Error, context: Context) -> String? {
        if error is CancellationError { return nil }

        if let apple = error as? ASAuthorizationError {
            return apple.code == .canceled ? nil : appleFailed
        }

        if let url = error as? URLError {
            switch url.code {
            case .cancelled:
                return nil
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
                 .internationalRoamingOff, .callIsActive:
                return offline
            case .timedOut:
                return timedOut
            default:
                // DNS, TLS and refused connections: the phone is online but
                // cannot reach Meadow, which from here looks like Meadow.
                return serverTrouble
            }
        }

        if let auth = error as? AuthError {
            return copy(for: auth, context: context)
        }

        if let backend = error as? BackendError {
            switch backend {
            case .constraint(let code, _) where code == "23505":
                return handleTaken
            // MW006 also guards photos and links; only the song refusal names a song.
            // shortcut: matches the server's wording, upgrade when the song guard gets its own error code.
            case .constraint(let code, let message) where code == "MW006" && message.contains("song"):
                return songRejected
            case .notConfigured:
                return notAvailable
            default:
                return serverTrouble
            }
        }

        if error is DecodingError { return serverTrouble }

        if let human = error as? HumanReadableError, let text = human.errorDescription {
            return text
        }

        return generic
    }

    private static func copy(for error: AuthError, context: Context) -> String? {
        switch error {
        case .notConfigured:
            return notAvailable
        case .notSignedIn, .sessionRejected:
            return "Your session ended. Sign in again."
        case .needsAppleAuthorization:
            return "Confirm with Apple to delete this account."
        case .emailBlocked:
            return AuthError.emailBlockedMessage
        case .invalidEmail:
            return EmailAddress.invalidMessage
        case .server:
            return serverTrouble
        case .http(let status, let code, let detail):
            return copy(status: status, code: code, detail: detail, context: context)
        }
    }

    private static func copy(status: Int, code: String?, detail: String, context: Context) -> String {
        let code = code?.uppercased() ?? ""
        let detail = detail.lowercased()

        if code == "EMAIL_NOT_VERIFIED" || detail.contains("not verified") { return needsVerification }
        if code.hasPrefix("USER_ALREADY_EXISTS") || detail.contains("already exists") { return alreadyRegistered }
        if code == "PASSWORD_TOO_SHORT" { return "Your password needs at least 8 characters." }
        if code == "PASSWORD_TOO_LONG" { return "That password is too long. Try a shorter one." }
        if code == "INVALID_EMAIL_OR_PASSWORD" || code == "INVALID_PASSWORD" || code == "USER_NOT_FOUND" {
            return wrongCredentials
        }
        if status == 429 { return tooManyTries }
        if status >= 500 { return serverTrouble }

        switch context {
        case .signIn where status == 401 || status == 400:
            return wrongCredentials
        case .appleSignIn:
            return appleFailed
        default:
            return status == 401 || status == 403 ? serverTrouble : generic
        }
    }
}
