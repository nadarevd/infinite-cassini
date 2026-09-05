import Foundation

/// Signup input policy, independent of SwiftUI so validation and suggestions
/// can be exercised without launching the app. Availability is server-owned;
/// a locally valid handle must never be presented as an available handle.
enum SignupIdentity {
    static let handleLimit = 20
    static let nameLimit = 50

    static func cleanName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func normalizedHandle(_ value: String) -> String {
        String(value.lowercased()
            .filter { $0.isLetter || $0.isNumber || $0 == "_" }
            .prefix(handleLimit))
    }

    static func suggestedHandle(from name: String) -> String {
        normalizedHandle(name).replacingOccurrences(of: "_", with: "")
    }

    static func isValid(name: String, handle: String) -> Bool {
        !cleanName(name).isEmpty && cleanName(name).count <= nameLimit
            && (3...handleLimit).contains(handle.count)
            && handle == normalizedHandle(handle)
    }

    static func initials(for name: String) -> String {
        let letters = cleanName(name).split(whereSeparator: \.isWhitespace)
            .prefix(2).compactMap(\.first).map(String.init).joined()
        return letters.uppercased()
    }
}