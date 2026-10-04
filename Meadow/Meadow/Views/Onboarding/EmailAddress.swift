import Foundation

/// Whether an address will get past sign-up.
///
/// The check used to be "contains @ and a dot", so `big@boydeku@gmail.com`
/// went through all of onboarding and only failed at account creation with
/// "[body.email] invalid email address". The server validates with zod's
/// `z.email()` (zod 4, through Better Auth's sign-up schema); this is the
/// same pattern, copied from `zod/v4/core/regexes.js`, so the app accepts
/// exactly what the server accepts. Update both together.
enum EmailAddress {

    /// zod 4's "practical email validation": one @, a local part of letters,
    /// digits and `_'+-.` that neither starts with a dot, contains two in a
    /// row nor ends with one (or `'`), and a domain of labels ending in a
    /// TLD of two or more letters.
    private static let pattern =
        #"^(?!\.)(?!.*\.\.)([A-Za-z0-9_'+\-\.]*)[A-Za-z0-9_+-]@([A-Za-z0-9][A-Za-z0-9\-]*\.)+[A-Za-z]{2,}$"#

    // The pattern is a constant, so a failure here is a programming error
    // caught by the first test run, not something a person could trigger.
    // swiftlint:disable:next force_try
    nonisolated(unsafe) private static let regex = try! Regex(pattern)

    static let invalidMessage = "Enter a valid email address."

    /// Judges the address as it will be sent: surrounding whitespace is
    /// trimmed first, as sign-up does.
    static func isValid(_ address: String) -> Bool {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        return (try? regex.wholeMatch(in: trimmed)) != nil
    }
}
