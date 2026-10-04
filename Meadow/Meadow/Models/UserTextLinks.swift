import Foundation

/// Turns the web links in something a person wrote into tappable links, and
/// nothing else.
///
/// People's words are never parsed as Markdown: `**bold**` stays as typed and
/// `[click](https://evil)` cannot dress one address up as another. Links are
/// found with `NSDataDetector`, and only http and https survive, so a post
/// cannot hand somebody a `tel:`, `sms:` or app-scheme link. A bare
/// "example.com" is detected as http by the detector and opened as https.
enum UserTextLinks {
    /// Built once: a detector compiles its patterns, and every post in the
    /// feed asks. Immutable after creation, so sharing it is safe. It can
    /// only fail for an invalid type mask, which this is not.
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    /// The web links in `text`, in order, with the range each one covers.
    static func links(in text: String) -> [(range: Range<String.Index>, url: URL)] {
        guard let detector else { return [] }
        let whole = NSRange(text.startIndex..., in: text)
        return detector.matches(in: text, range: whole).compactMap { match in
            guard let detected = match.url, let range = Range(match.range, in: text),
                  let url = webURL(detected, typedScheme: text[range].contains("://")) else {
                return nil
            }
            return (range, url)
        }
    }

    /// `text` as plain characters, with each web link marked as a link and
    /// underlined (colour alone would fail people who cannot tell it apart).
    static func attributed(_ text: String) -> AttributedString {
        var result = AttributedString()
        var cursor = text.startIndex
        for link in links(in: text) {
            result += AttributedString(text[cursor..<link.range.lowerBound])
            var linked = AttributedString(text[link.range])
            linked.link = link.url
            linked.underlineStyle = .single
            result += linked
            cursor = link.range.upperBound
        }
        result += AttributedString(text[cursor...])
        return result
    }

    /// http and https only. The detector reports "example.com" as
    /// `http://example.com`; written without a scheme, it opens over https.
    static func webURL(_ url: URL, typedScheme: Bool = true) -> URL? {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              url.host() != nil else { return nil }
        guard !typedScheme, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.scheme = "https"
        return components.url ?? url
    }
}
