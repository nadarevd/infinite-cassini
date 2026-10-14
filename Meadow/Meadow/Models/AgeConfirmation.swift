import Foundation

/// "I'm 13 or older": required before an account is made.
///
/// Meadow's terms set 13 as the minimum. There is no server column for the
/// answer yet, so the time it was given is kept on the device; when one
/// exists, `confirmedAt` is what to send.
enum AgeConfirmation {
    static let minimumAge = 13
    static let defaultsKey = "meadow.ageConfirmedAt"

    static func record(at date: Date = .now, in defaults: UserDefaults = .standard) {
        defaults.set(date, forKey: defaultsKey)
    }

    static func confirmedAt(in defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: defaultsKey) as? Date
    }

    /// The account step's gate: email and password make an account only with
    /// the terms accepted and the age confirmed. Pure, for tests.
    static func accountStepIsComplete(emailIsValid: Bool, emailIsTaken: Bool, passwordLength: Int,
                                      acceptedTerms: Bool, confirmedAge: Bool) -> Bool {
        emailIsValid && !emailIsTaken && passwordLength >= 8 && acceptedTerms && confirmedAge
    }
}
