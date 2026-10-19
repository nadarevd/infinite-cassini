import Foundation

/// The check every piece of text somebody else will read goes through before
/// it is sent: seed notes, posts, replies, comments, and the name, handle,
/// bio, website and location on a profile.
///
/// App Store Guideline 1.2 asks for "a method for filtering objectionable
/// material from being posted". This is the first line of that, not the
/// whole of it. A word list cannot judge context, so it holds only terms that
/// are unacceptable in any context (slurs), and everything it misses is left
/// to reports, blocks and the moderation queue (sheepjet MODERATION.md).
///
/// Matching is on whole words after folding case, accents and the usual
/// digit swaps, so "Scunthorpe" and "classic" pass. Handles have no spaces,
/// so for them the terms of five letters or more are also matched inside the handle.
enum ObjectionableText {
    /// Shown when a write is refused. Says what to do, not what was found.
    static let message = "That includes words Meadow doesn't allow. Change it and try again."

    /// The SQLSTATE the server's text filter raises (sheepjet 048).
    static let serverCode = "MWT01"

    struct Refused: HumanReadableError {
        var errorDescription: String? { ObjectionableText.message }
    }

    /// Throws `Refused` when any of `fields` contains a blocked term.
    static func check(_ fields: String?...) throws {
        for field in fields {
            if let field, contains(field) { throw Refused() }
        }
    }

    /// Throws `Refused` when a handle contains a blocked term anywhere.
    static func checkHandle(_ handle: String) throws {
        let folded = fold(handle).filter(\.isLetter)
        if terms.contains(where: { $0.count >= 5 && folded.contains($0) }) || contains(handle) {
            throw Refused()
        }
    }

    static func contains(_ text: String) -> Bool {
        let words = fold(text)
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
        return words.contains { word in
            [word, String(word.dropLast()), String(word.dropLast(2))].contains(where: terms.contains)
                && (terms.contains(word) || word.hasSuffix("s") || word.hasSuffix("z"))
        }
    }

    // MARK: - Internals

    /// Lowercased, accents removed, and digits or symbols that stand in for
    /// letters turned back into them.
    static func fold(_ text: String) -> String {
        let base = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                locale: nil).lowercased()
        let swaps: [Character: Character] = [
            "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i",
        ]
        return String(base.map { swaps[$0] ?? $0 })
    }

    /// Slurs only. Kept short and unambiguous on purpose: a word that has an
    /// innocent meaning belongs to the reporting queue, not here.
    private static let terms: Set<String> = [
        "nigger", "nigga", "niggah", "faggot", "fagot", "fag", "kike", "spic", "chink",
        "gook", "wetback", "tranny", "retard", "raghead", "towelhead", "coon",
        "beaner", "dyke", "paki", "sandnigger", "kyke",
    ]
}
