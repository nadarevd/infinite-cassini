import XCTest
@testable import Meadow

/// Tests for curators and the per-account planting limit (021).
///
/// The flag and the limit come from the server and are never written by the
/// app, so what matters here is that they decode, default safely when an
/// older server or a cached row leaves them out, and that "drops left"
/// follows the account's own limit.
final class CuratorTests: XCTestCase {

    func testNormalLimitIsTen() {
        XCTAssertEqual(GameRules.freeWeeklyDropLimit, 10)
        XCTAssertEqual(PlantingAllowance.standard, PlantingAllowance(used: 0, weeklyLimit: 10))
    }

    func testRemainingFollowsTheAccountsLimit() {
        XCTAssertEqual(PlantingAllowance(used: 3, weeklyLimit: 10).remaining(enforcing: true), 7)
        XCTAssertEqual(PlantingAllowance(used: 11, weeklyLimit: 500).remaining(enforcing: true), 489, "a curator plants past ten")
        XCTAssertEqual(PlantingAllowance(used: 12, weeklyLimit: 10).remaining(enforcing: true), 0, "never negative")
    }

    func testPlantingIsUnlimitedForNow() throws {
        // A paid-launch build enforces whatever limit the server sends
        // (PlantingAllowance.isEnforced); FreeUserGuardRailTests covers it.
        try XCTSkipIf(BetaMode.paidLaunch, "the limit is enforced at paid launch")
        XCTAssertFalse(GameRules.weeklyPlantingLimitEnabled, "the limit is off for the tester round")
        let spent = PlantingAllowance(used: 12, weeklyLimit: 10)
        XCTAssertNil(spent.remaining, "an old server's limit is ignored while the switch is off")
        XCTAssertTrue(spent.isUnlimited)
        XCTAssertNil(spent.remaining(enforcing: false))
    }

    func testNullLimitIsUnlimitedEvenWhenEnforcing() {
        XCTAssertNil(PlantingAllowance(used: 40, weeklyLimit: nil).remaining(enforcing: true),
                     "026 answers weekly_limit null: no limit")
    }

    func testDecodesPlantingAllowance() throws {
        let rows = try JSONDecoder().decode([PlantingAllowance].self,
                                            from: Data(#"[{"used":4,"weekly_limit":500}]"#.utf8))
        XCTAssertEqual(rows.first, PlantingAllowance(used: 4, weeklyLimit: 500))
    }

    func testDecodesUnlimitedAllowance() throws {
        let rows = try JSONDecoder().decode([PlantingAllowance].self,
                                            from: Data(#"[{"used":4,"weekly_limit":null}]"#.utf8))
        XCTAssertEqual(rows.first, PlantingAllowance(used: 4, weeklyLimit: nil))
    }

    func testMarkerRowCarriesTheCuratorFlag() throws {
        XCTAssertTrue(try seedRow(curator: "true").asSeed().planterIsCurator)
        XCTAssertFalse(try seedRow(curator: "false").asSeed().planterIsCurator)
        XCTAssertFalse(try seedRow(curator: nil).asSeed().planterIsCurator, "garden rows have no flag")
    }

    func testSeedCacheToleratesAMissingFlag() throws {
        var seed = try seedRow(curator: "true").asSeed()
        XCTAssertTrue(try JSONDecoder().decode(Seed.self, from: JSONEncoder().encode(seed)).planterIsCurator)
        seed.planterIsCurator = false
        // Sorted keys put `planterMarkerSkin` right after the flag, so the
        // flag always has a trailing comma to take with it.
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let encoded = try XCTUnwrap(String(data: try encoder.encode(seed), encoding: .utf8))
        let stripped = encoded.replacingOccurrences(of: #""planterIsCurator":false,"#, with: "")
        XCTAssertNotEqual(stripped, encoded, "the flag was there to remove")
        XCTAssertFalse(try JSONDecoder().decode(Seed.self, from: Data(stripped.utf8)).planterIsCurator)
    }

    func testProfileFlagDecodesAndDefaults() throws {
        let curator = UserProfile(id: UUID(), handle: "meadow", displayName: "Meadow", isCurator: true)
        XCTAssertTrue(try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(curator)).isCurator)
        let old = try JSONDecoder().decode(UserProfile.self,
                                           from: Data(#"{"id":"\#(UUID().uuidString)","handle":"riya"}"#.utf8))
        XCTAssertFalse(old.isCurator, "a profile saved before curators existed is not one")
    }

    func testDemoWorldHasACurator() {
        check(MockFixtures.meadowCurator.isCurator, "the demo's Meadow account is a curator")
        check(!MockFixtures.personas.contains(where: \.isCurator), "no ordinary persona is")
        check(!MockFixtures.curatedBlueprints.isEmpty, "and it has planted something")
    }

    private func seedRow(curator: String?) throws -> PostgRESTBackend.SeedRow {
        let flag = curator.map { #","planter_is_curator":\#($0)"# } ?? ""
        let json = """
        {"id":"\(UUID().uuidString)","user_id":"\(UUID().uuidString)",
         "provider":"preview_catalog","provider_track_id":"1","track_name":"Holocene",
         "artist_name":"Bon Iver","message":null,"lat":43.66,"lng":-79.38,
         "created_at":"2026-10-01T12:00:00Z","expires_at":"2026-10-08T12:00:00Z"\(flag)}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PostgRESTBackend.SeedRow.self, from: Data(json.utf8))
    }
}
