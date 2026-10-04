import XCTest
@testable import Meadow

/// Links in what people write: web links only, nothing else formatted.
final class UserTextLinksTests: XCTestCase {

    private func urls(_ text: String) -> [String] {
        UserTextLinks.links(in: text).map(\.url.absoluteString)
    }

    func testFindsWebLinks() {
        XCTAssertEqual(urls("Setlist at https://example.com/set?x=1, see you"), ["https://example.com/set?x=1"])
        XCTAssertEqual(urls("http://a.example.org and https://b.example.org"),
                       ["http://a.example.org", "https://b.example.org"])
    }

    func testBareDomainOpensOverHTTPS() {
        XCTAssertEqual(urls("lineup at waterfrontsessions.ca/tonight."), ["https://waterfrontsessions.ca/tonight"])
    }

    func testOtherSchemesAreNotLinks() {
        XCTAssertEqual(urls("mail me a@example.com"), [])
        XCTAssertEqual(urls("call 416-555-0199"), [])
        XCTAssertEqual(urls("ftp://example.com/file"), [])
        XCTAssertEqual(urls("no links here"), [])
    }

    func testAttributedKeepsTextAndMarksOnlyTheLink() {
        let text = "**not bold** [x](https://evil.example) then https://example.com end"
        let attributed = UserTextLinks.attributed(text)
        XCTAssertEqual(String(attributed.characters), text, "the words are untouched: no Markdown")
        let links = attributed.runs.compactMap(\.link)
        XCTAssertEqual(links.map(\.absoluteString), ["https://evil.example", "https://example.com"],
                       "the bracket syntax gives no disguise: the visible address is the link")
        let linkedText = attributed.runs.filter { $0.link != nil }.map { String(attributed[$0.range].characters) }
        XCTAssertEqual(linkedText, ["https://evil.example", "https://example.com"])
        check(attributed.runs.filter { $0.link != nil }.allSatisfy { $0.underlineStyle == .single },
              "links are underlined, not colour alone")
    }

    func testEmptyAndLinkOnly() {
        XCTAssertEqual(String(UserTextLinks.attributed("").characters), "")
        XCTAssertEqual(UserTextLinks.attributed("https://example.com").runs.count, 1)
    }

    func testWebURLRules() {
        XCTAssertNil(UserTextLinks.webURL(URL(string: "javascript:alert(1)")!))
        XCTAssertNil(UserTextLinks.webURL(URL(string: "https:")!))
        XCTAssertEqual(UserTextLinks.webURL(URL(string: "http://example.com")!, typedScheme: true)?.scheme, "http")
        XCTAssertEqual(UserTextLinks.webURL(URL(string: "http://example.com")!, typedScheme: false)?.scheme, "https")
    }
}
