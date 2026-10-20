import Foundation

/// The answer to "How did you hear about Meadow?".
///
/// Raw values are 037's `signup_sources.source` check, a published contract:
/// a rename needs a migration.
enum HeardFrom: String, CaseIterable, Identifiable, Codable {
    case tiktok, instagram
    case xSocial = "x"
    case linkedin, reddit
    case productHunt = "product_hunt"
    case friend, seed, press, other

    var id: String { rawValue }

    /// The chips the sign-up step offers, in order. "Press" stays a case so
    /// a draft saved with it still decodes and 037's check is unchanged, but
    /// it is no longer offered: in the beta nobody has written about Meadow.
    static let choices = allCases.filter { $0 != .press }

    var title: String {
        switch self {
        case .tiktok:      return "TikTok"
        case .instagram:   return "Instagram"
        case .xSocial:     return "X"
        case .linkedin:    return "LinkedIn"
        case .reddit:      return "Reddit"
        case .productHunt: return "Product Hunt"
        case .friend:      return "A friend"
        case .seed:        return "Saw a seed"
        case .press:       return "Press"
        case .other:       return "Other"
        }
    }
}

/// What the optional sign-up step collected, held with the other answers
/// until there is an account to write it onto (and kept in
/// `PendingProfileDraft` across email confirmation).
struct SignupAttribution: Codable, Equatable {
    var heardFrom: HeardFrom?
    /// Only sent for `.other`.
    var detail = ""
    var inviteCode = ""

    static let detailLimit = 60

    var isEmpty: Bool { heardFrom == nil && inviteCode.trimmingCharacters(in: .whitespaces).isEmpty }

    enum CodeFormat { case empty, wellFormed, malformed }

    /// The typed code's shape, for the field's check. Format only: whether a
    /// code belongs to anyone is the server's to say, after sign-up.
    var codeFormat: CodeFormat {
        let typed = inviteCode.trimmingCharacters(in: .whitespaces)
        if typed.isEmpty { return .empty }
        return Self.normalizedCode(typed) == nil ? .malformed : .wellFormed
    }

    /// What `set_signup_source` gets: nil detail unless "Other" with words.
    var sourceDetail: String? {
        guard heardFrom == .other else { return nil }
        let words = detail.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return words.isEmpty ? nil : String(words.prefix(Self.detailLimit))
    }

    /// 037's `meadow_normalize_referral_code`: case, dashes and spaces
    /// ignored, O/I/L read as 0/1/1 (Crockford), then exactly 8 of its 32
    /// characters. Nil when what is left is not a code.
    static func normalizedCode(_ raw: String) -> String? {
        let code = String(raw.uppercased().filter { !$0.isWhitespace && $0 != "-" }
            .map { $0 == "O" ? "0" : ($0 == "I" || $0 == "L") ? "1" : $0 })
        let alphabet = Set("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
        return code.count == 8 && code.allSatisfy(alphabet.contains) ? code : nil
    }

    /// A code as people read it aloud: two groups of four ("K7QM 2XPA").
    /// Anything that is not a well-formed code is returned as it came.
    static func grouped(_ code: String) -> String {
        guard let code = normalizedCode(code) else { return code }
        return "\(code.prefix(4)) \(code.suffix(4))"
    }

    /// The link a code is shared as: the site root, which reads `ref`. The tags let the web page's counts tell
    /// invites apart from posts.
    static func inviteLink(for code: String) -> URL {
        // swiftlint:disable:next force_unwrapping
        let page = URL(string: APIConfig.webURL)!.appending(path: "/")
        return page.appending(queryItems: [URLQueryItem(name: "ref", value: code),
                                           URLQueryItem(name: "utm_source", value: "invite"),
                                           URLQueryItem(name: "utm_medium", value: "referral")])
    }
}
