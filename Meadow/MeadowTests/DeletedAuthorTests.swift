import XCTest
@testable import Meadow

/// Tests for seeds whose planter deleted their account.
///
/// A collected seed outlives its planter as an anonymous seed: no `user_id`,
/// no message, and an 8-hex tag the app shows in place of a name. These pin
/// the label and the decoding, because a strict decoder here would empty a
/// collector's whole garden the day one planter left.
final class DeletedAuthorTests: XCTestCase {

    func testLabelUsesTheTag() {
        XCTAssertEqual(DeletedAuthor(tag: "3f9a1c07").label, "deleted-account-3f9a1c07")
    }

    func testLabelWithoutATagStillReads() {
        XCTAssertEqual(DeletedAuthor(tag: nil).label, "deleted-account")
        XCTAssertEqual(DeletedAuthor(tag: "").label, "deleted-account")
    }

    func testOnlyAMissingPlanterMakesASeedAnonymous() throws {
        var seed = try decodeRow(userID: "null", tag: "null").asSeed()
        XCTAssertEqual(seed.deletedAuthor, DeletedAuthor(tag: nil))
        seed.planterID = UUID()
        seed.deletedAuthorTag = "3f9a1c07"
        XCTAssertNil(seed.deletedAuthor, "a planter who still exists is never anonymous")
    }

    func testDecodesAnAnonymousServerRow() throws {
        let seed = try decodeRow(userID: "null", tag: "\"3f9a1c07\"").asSeed()
        XCTAssertNil(seed.planterID)
        XCTAssertNil(seed.message)
        XCTAssertEqual(seed.deletedAuthorTag, "3f9a1c07")
        XCTAssertEqual(seed.deletedAuthor?.label, "deleted-account-3f9a1c07")
        XCTAssertEqual(seed.track.title, "Holocene")
    }

    func testDecodesANormalServerRow() throws {
        let planter = UUID()
        let seed = try decodeRow(userID: "\"\(planter.uuidString)\"", tag: "null").asSeed()
        XCTAssertEqual(seed.planterID, planter)
        XCTAssertNil(seed.deletedAuthor)
    }

    /// The model's own decoder (seeds cached on disk) tolerates a missing
    /// planter the same way the server row does.
    func testSeedRoundTripsWithoutAPlanter() throws {
        let original = try decodeRow(userID: "null", tag: "\"3f9a1c07\"").asSeed()
        let decoded = try JSONDecoder().decode(Seed.self, from: JSONEncoder().encode(original))
        XCTAssertNil(decoded.planterID)
        XCTAssertEqual(decoded.deletedAuthorTag, "3f9a1c07")
    }

    private func decodeRow(userID: String, tag: String) throws -> PostgRESTBackend.SeedRow {
        let json = """
        {"id":"\(UUID().uuidString)","user_id":\(userID),"deleted_author_tag":\(tag),
         "provider":"preview_catalog","provider_track_id":"1","track_name":"Holocene",
         "artist_name":"Bon Iver","message":null,"lat":43.66,"lng":-79.38,
         "created_at":"2026-10-01T12:00:00Z","expires_at":"2026-10-08T12:00:00Z"}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PostgRESTBackend.SeedRow.self, from: Data(json.utf8))
    }
}
