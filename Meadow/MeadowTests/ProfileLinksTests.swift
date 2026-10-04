import XCTest
@testable import Meadow

/// Website and location rules for the profile (022 enforces the same).
final class ProfileLinksTests: XCTestCase {

    func testEmptyWebsiteIsAllowed() {
        XCTAssertEqual(ProfileLinks.website("   "), .empty)
        check(ProfileLinks.website("").canSave, "no website saves")
        XCTAssertNil(ProfileLinks.website("").url)
    }

    func testBareDomainBecomesHTTPS() {
        XCTAssertEqual(ProfileLinks.website(" example.com ").url?.absoluteString, "https://example.com")
        XCTAssertEqual(ProfileLinks.website("www.riya.ca/mixes?x=1").url?.absoluteString,
                       "https://www.riya.ca/mixes?x=1")
    }

    func testHTTPAndHTTPSKeepTheirScheme() {
        XCTAssertEqual(ProfileLinks.website("http://example.com").url?.absoluteString, "http://example.com")
        XCTAssertEqual(ProfileLinks.website("HTTPS://Example.com/a").url?.absoluteString, "HTTPS://Example.com/a")
    }

    func testOtherSchemesAreRefused() {
        for input in ["javascript://example.com/%0Aalert(1)", "ftp://example.com", "file:///etc/passwd",
                      "tel://5551234", "mailto://a@example.com"] {
            check(!ProfileLinks.website(input).canSave, "\(input) is refused")
        }
    }

    func testMalformedAddressesAreRefused() {
        for input in ["example", "exa mple.com", "https://", "https://user:pw@example.com",
                      "https://user@example.com", "https://exa_mple.com", "https://example..com",
                      "https://.example.com"] {
            check(!ProfileLinks.website(input).canSave, "\(input) is refused")
        }
        if case .invalid(let reason) = ProfileLinks.website("exa mple.com") {
            check(reason.contains("spaces"), "a space gets its own reason")
        } else {
            XCTFail("a space is invalid")
        }
    }

    func testWebsiteLengthLimit() {
        let host = String(repeating: "a", count: 80) + ".com"
        check(ProfileLinks.website(host).canSave, "92 characters with https:// is fine")
        let long = String(repeating: "a", count: 95) + ".com"
        check(!ProfileLinks.website(long).canSave, "over 100 once https:// is added")
        check(!ProfileLinks.website(String(repeating: "a", count: 101)).canSave, "over 100 as typed")
    }

    func testDisplayHost() {
        XCTAssertEqual(ProfileLinks.displayHost(URL(string: "https://www.riya.ca/mixes")!), "riya.ca")
        XCTAssertEqual(ProfileLinks.displayHost(URL(string: "http://example.com")!), "example.com")
    }

    func testOpenableWebsite() {
        XCTAssertNil(ProfileLinks.openableWebsite(nil))
        XCTAssertNil(ProfileLinks.openableWebsite(URL(string: "javascript:alert(1)")))
        XCTAssertEqual(ProfileLinks.openableWebsite(URL(string: "https://example.com")),
                       URL(string: "https://example.com"))
    }

    func testLocationIsOneTrimmedLine() {
        XCTAssertEqual(ProfileLinks.location("  Queen   West\n Toronto "), "Queen West Toronto")
        XCTAssertNil(ProfileLinks.location(" \n\t "))
    }

    func testMetaItemsHideWhatIsEmpty() {
        let joined = Date(timeIntervalSince1970: 1_772_668_800) // 5 March 2026
        let english = Locale(identifier: "en_US")
        var profile = UserProfile(id: UUID(), handle: "riya", displayName: "Riya", joinedAt: joined)
        XCTAssertEqual(ProfileMetaItem.items(for: profile, locale: english).map(\.text), ["Joined Mar 2026"])

        profile.location = "Toronto"
        profile.website = URL(string: "https://www.example.com/me")
        let items = ProfileMetaItem.items(for: profile, locale: english)
        XCTAssertEqual(items.map(\.symbol), ["calendar", "mappin.and.ellipse", "link"])
        XCTAssertEqual(items.map(\.text), ["Joined Mar 2026", "Toronto", "example.com"])
        XCTAssertEqual(items.last?.link, URL(string: "https://www.example.com/me"))
        check(items.prefix(2).allSatisfy { $0.link == nil }, "only the website is a link")

        profile.location = "   "
        profile.website = URL(string: "ftp://example.com")
        XCTAssertEqual(ProfileMetaItem.items(for: profile, locale: english).count, 1,
                       "blank location and unsafe website are both hidden")
    }

    func testPatchWritesExplicitNulls() throws {
        var profile = UserProfile(id: UUID(), handle: "riya", displayName: "Riya",
                                  avatarURL: URL(fileURLWithPath: "/tmp/a.jpg"))
        var json = try XCTUnwrap(String(data: JSONEncoder().encode(ProfilePatch(profile)), encoding: .utf8))
        for key in ["\"website\":null", "\"location\":null", "\"avatar_url\":null",
                    "\"banner_url\":null", "\"favorite_track\":null", "\"display_name\":\"Riya\""] {
            check(json.contains(key), "patch has \(key)")
        }
        profile.website = URL(string: "https://example.com")
        profile.location = " Toronto  ON "
        json = try XCTUnwrap(String(data: JSONEncoder().encode(ProfilePatch(profile)), encoding: .utf8))
        check(json.contains("\"location\":\"Toronto ON\""), "location is cleaned before it is sent")
        check(json.contains("example.com"), "website is sent")
    }
}
