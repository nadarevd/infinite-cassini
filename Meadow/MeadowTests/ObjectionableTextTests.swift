import XCTest
@testable import Meadow

/// The word filter on text other people read (Guideline 1.2).
final class ObjectionableTextTests: XCTestCase {

    func testSlursAreRefusedThroughCaseAccentsAndDigits() {
        XCTAssertTrue(ObjectionableText.contains("you FAGGOT"))
        XCTAssertTrue(ObjectionableText.contains("f4gg0t"))
        XCTAssertTrue(ObjectionableText.contains("retards everywhere"))
        XCTAssertThrowsError(try ObjectionableText.check("fine", "a kike"))
    }

    func testOrdinaryWordsPass() {
        for text in ["Scunthorpe at dusk", "classic", "Pakistan trip", "raccoon", "spice market",
                     "retardant", "Why this song, why here?"] {
            XCTAssertFalse(ObjectionableText.contains(text), text)
        }
        XCTAssertNoThrow(try ObjectionableText.check(nil, "", "hello"))
    }

    func testHandlesAreMatchedInside() {
        XCTAssertThrowsError(try ObjectionableText.checkHandle("bigfaggot99"))
        XCTAssertNoThrow(try ObjectionableText.checkHandle("pakistan_beats"))
        XCTAssertNoThrow(try ObjectionableText.checkHandle("mia"))
    }

    /// The server refuses with the same sentence (sheepjet 048).
    func testTheServerCodeMatchesMigration048() {
        XCTAssertEqual(ObjectionableText.serverCode, "MWT01")
        XCTAssertEqual(ObjectionableText.Refused().localizedDescription, ObjectionableText.message)
    }
}
