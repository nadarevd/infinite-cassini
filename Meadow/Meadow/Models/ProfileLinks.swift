import Foundation

/// The two optional facts a profile can carry beside its join date: a website
/// and a place the person chooses to name (typed, never read from GPS).
///
/// The rules live here, not in the sheet, so the server's check constraints
/// (022) and the app agree, and both can be tested without a view.
enum ProfileLinks {
    /// Matches `profiles_website_shape` in 022.
    static let websiteMaxLength = 100
    /// Matches `profiles_location_shape` in 022.
    static let locationMaxLength = 40

    /// What the website field holds right now.
    enum Website: Equatable {
        /// Nothing typed: the profile has no website.
        case empty
        /// A link the server will accept, already normalised.
        case valid(URL)
        case invalid(String)

        /// Empty or valid: nothing stands in the way of Save.
        var canSave: Bool {
            if case .invalid = self { return false }
            return true
        }

        /// The value to save; nil for both empty and invalid.
        var url: URL? {
            if case .valid(let url) = self { return url }
            return nil
        }
    }

    /// Checks and normalises what somebody typed. "example.com" becomes
    /// "https://example.com"; only http and https are allowed, because a
    /// tapped link must open a web page and nothing else.
    static func website(_ input: String) -> Website {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .empty }
        if trimmed.count > websiteMaxLength {
            return .invalid("Keep it under \(websiteMaxLength) characters.")
        }
        if trimmed.contains(where: \.isWhitespace) {
            return .invalid("A web address has no spaces.")
        }
        let candidate = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return .invalid("Use a web address starting with http or https.")
        }
        guard let host = components.host, isPlausibleHost(host),
              components.user == nil, components.password == nil,
              let url = components.url, url.absoluteString.count <= websiteMaxLength else {
            return .invalid("That doesn't look like a web address.")
        }
        return .valid(url)
    }

    /// A dot, no empty labels, nothing outside letters, digits, hyphens and
    /// dots, in ASCII, as the server's `meadow_profile_website_ok` (022) requires.
    private static func isPlausibleHost(_ host: String) -> Bool {
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2 else { return false }
        return labels.allSatisfy { label in
            !label.isEmpty && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
        }
    }

    /// The host alone, without "www.", as the profile header shows it.
    static func displayHost(_ url: URL) -> String {
        let host = url.host() ?? url.absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    /// One line of plain text: runs of spaces and line breaks collapse to one
    /// space and the ends are trimmed. Nil when nothing is left.
    static func location(_ input: String) -> String? {
        let words = input.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let joined = words.joined(separator: " ")
        return joined.isEmpty ? nil : joined
    }

    /// The profile's website, but only one that is still safe to open: a
    /// stale or hand-edited cache never reaches `openURL` unchecked.
    static func openableWebsite(_ url: URL?) -> URL? {
        guard let url else { return nil }
        return website(url.absoluteString).url
    }
}
