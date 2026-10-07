import Foundation

/// Turns what somebody typed into safe PostgREST `ilike` patterns.
///
/// Pure, so the rules can be checked without a server. PostgREST reads `,`,
/// `(`, `)` and `.` as syntax inside an `or=(...)` filter, and `*`, `%` and
/// `_` are wildcards to `ilike`, so typed text is cut down to what a handle
/// or a display name can contain before it goes anywhere near a filter.
enum PeopleSearchQuery {
    /// The text to match against handles and names, or nil when nothing
    /// searchable is left. "@OliviaPebler" searches for "oliviapebler".
    static func term(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasPrefix("@") { text.removeFirst() }
        let kept = text.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) || scalar == "_" || scalar == "'" || scalar == "-"
                ? Character(scalar) : " "
        }
        let words = String(kept).split(separator: " ")
        guard !words.isEmpty else { return nil }
        return words.joined(separator: " ").lowercased()
    }

    /// `ilike` treats `_` as "any one character". Escaped, so a handle check
    /// for "olivia_p" does not report "oliviaxp" as the same name.
    static func literalPattern(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    /// The `or` filter for a partial, case-insensitive match on either column.
    /// Takes a `term(_:)` result, which holds nothing PostgREST reads as
    /// syntax. A `_` left as a wildcard only widens a search, never hides a
    /// match, so it is not escaped here. Words match in order with anything
    /// between them, so "dr dre" finds "Dr. Dre".
    static func orFilter(for term: String) -> String {
        let pattern = "*" + term.replacingOccurrences(of: " ", with: "*") + "*"
        return "(handle.ilike.\(pattern),display_name.ilike.\(pattern))"
    }

    /// The exact handle first, then handles and names that start with the
    /// term, then everything else, each group in the order it arrived.
    static func ranked(_ people: [ActivityActor], for term: String) -> [ActivityActor] {
        let squashed = term.replacingOccurrences(of: " ", with: "")
        func score(_ person: ActivityActor) -> Int {
            let handle = person.handle.lowercased(), name = person.displayName.lowercased()
            if handle == squashed { return 0 }
            if handle.hasPrefix(squashed) { return 1 }
            if name.hasPrefix(term) { return 2 }
            return 3
        }
        return people.enumerated()
            .sorted { (score($0.element), $0.offset) < (score($1.element), $1.offset) }
            .map(\.element)
    }
}
