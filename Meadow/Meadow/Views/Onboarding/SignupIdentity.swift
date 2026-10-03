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

    /// What to try, in order, when the plain handle may be taken: the name
    /// itself, then with two digits, then three, then four. Digits are
    /// appended after trimming, so a long name still fits the limit with its
    /// suffix rather than losing the suffix to the cut. Random rather than
    /// counting up, because "denis1" through "denis9" are exactly what the
    /// last nine Denises were offered.
    static func handleCandidates(from name: String, count: Int = 5) -> [String] {
        let base = suggestedHandle(from: name)
        guard base.count >= 3 else { return base.isEmpty ? [] : [base] }
        var candidates = [base]
        var seen: Set<String> = [base]
        let widths = [2, 2, 3, 3, 4, 4, 4]
        for width in widths where candidates.count < count {
            let digits = String(Int.random(in: 0..<Int(pow(10, Double(width)))))
            let padded = String(repeating: "0", count: width - digits.count) + digits
            let candidate = String(base.prefix(handleLimit - width)) + padded
            if seen.insert(candidate).inserted { candidates.append(candidate) }
        }
        return candidates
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