import XCTest
import SwiftUI
@testable import Meadow

/// Nameplates in 1.0 (docs/nameplates/CONTRACT.md): decoding, the picker's
/// locked/owned logic, the optimistic equip, and the planter row fallback.
@MainActor
final class NameplateTests: XCTestCase {

    // MARK: Decoding

    func testProfileRowDecodesNameplateID() throws {
        XCTAssertEqual(try row(extra: #","nameplate_id":"toronto""#).asProfile().nameplateID, "toronto")
    }

    func testProfileRowWithNullOrMissingNameplateDecodesAsNone() throws {
        XCTAssertNil(try row(extra: #","nameplate_id":null"#).asProfile().nameplateID)
        XCTAssertNil(try row(extra: "").asProfile().nameplateID, "an older server has no column")
    }

    func testUserProfileOnDiskRoundTripsAndToleratesOldCopies() throws {
        var profile = UserProfile(id: UUID(), handle: "riya", displayName: "Riya")
        profile.nameplateID = "aurora"
        let copy = try JSONDecoder().decode(UserProfile.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(copy.nameplateID, "aurora")
        let old = Data(#"{"id":"\#(UUID().uuidString)","handle":"riya"}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(UserProfile.self, from: old).nameplateID)
    }

    func testEquipBodySendsNullForNone() throws {
        let none = String(decoding: try JSONEncoder().encode(EquipNameplateBody(nameplateID: nil)), as: UTF8.self)
        XCTAssertEqual(none, #"{"nameplate_id":null}"#)
        let some = String(decoding: try JSONEncoder().encode(EquipNameplateBody(nameplateID: "toronto")), as: UTF8.self)
        XCTAssertEqual(some, #"{"nameplate_id":"toronto"}"#)
    }

    // MARK: Picker

    private let catalog = NameplateStore.bundled

    func testSectionsInOrderWithEveryNameplate() {
        let sections = NameplatePickerLogic.sections(catalog)
        XCTAssertEqual(sections.map(\.group), [.weather, .nature, .city, .fantasy])
        XCTAssertEqual(sections.map { $0.items.count }, [7, 3, 12, 3])
        XCTAssertEqual(sections.map { NameplatePickerLogic.title($0.group) }, ["Weather", "Nature", "Cities", "Fantasy"])
    }

    func testCitiesAreNamedByCityOnly() {
        let cities = catalog.filter { $0.group == .city }.map(\.name)
        XCTAssertTrue(cities.contains("Toronto"))
        XCTAssertTrue(cities.allSatisfy { !$0.contains("Tower") && !$0.contains("Bridge") && !$0.contains("—") })
    }

    func testFreeAreOwnedAndFantasyIsLockedUntilEarned() throws {
        let sunset = try XCTUnwrap(catalog.first { $0.id == "sunset" })
        let ember = try XCTUnwrap(catalog.first { $0.id == "ember" })
        XCTAssertEqual(NameplatePickerLogic.state(sunset, owned: [], equipped: nil), .owned)
        XCTAssertEqual(NameplatePickerLogic.state(ember, owned: [], equipped: nil), .locked)
        XCTAssertFalse(NameplatePickerLogic.canEquip(ember, owned: []))
        XCTAssertEqual(NameplatePickerLogic.state(ember, owned: ["ember"], equipped: nil), .owned)
        XCTAssertTrue(NameplatePickerLogic.canEquip(ember, owned: ["ember"]))
        XCTAssertEqual(NameplatePickerLogic.state(ember, owned: ["ember"], equipped: "ember"), .equipped)
        XCTAssertNotNil(ember.earnHint)
    }

    func testOptimisticEquipKeepsTheNewOneOnSuccess() async {
        var worn: String? = "sunset"
        var sent: [String?] = []
        let failure = await NameplateEquip.run(to: "toronto", from: worn, set: { worn = $0 },
                                               remote: { sent.append($0) })
        XCTAssertNil(failure)
        XCTAssertEqual(worn, "toronto")
        XCTAssertEqual(sent, ["toronto"])
    }

    func testOptimisticEquipRollsBackOnFailure() async {
        var worn: String? = "sunset"
        var seen: [String?] = []
        let failure = await NameplateEquip.run(to: "ember", from: worn, set: { worn = $0; seen.append($0) },
                                               remote: { _ in throw BackendError.constraint(code: "MWN01", message: "Not yours yet.") })
        XCTAssertNotNil(failure)
        XCTAssertEqual(seen, ["ember", "sunset"], "shown at once, then put back")
        XCTAssertEqual(worn, "sunset")
        let message = NameplateEquip.message(for: "Ember", error: failure!)
        XCTAssertTrue(message.hasPrefix("Couldn't put on Ember."))
        XCTAssertFalse(message.contains("—"))
    }

    func testEquipSameIsANoOp() async {
        var calls = 0
        _ = await NameplateEquip.run(to: nil, from: nil, set: { _ in calls += 1 }, remote: { _ in calls += 1 })
        XCTAssertEqual(calls, 0)
    }

    // MARK: Quests

    func testQuestMappingAndNewlyEarned() {
        XCTAssertEqual(NameplateRewards.nameplate(forQuest: "plant-25"), "ember")
        XCTAssertEqual(NameplateRewards.nameplate(forQuest: "walk-50k"), "starfield")
        XCTAssertNil(NameplateRewards.nameplate(forQuest: "daily-plant"))
        XCTAssertEqual(NameplateRewards.earned(byLevel: 9), [])
        XCTAssertEqual(NameplateRewards.earned(byLevel: 10), ["sakura"])
        let new = NameplateRewards.newlyEarned(before: ["sunset", "ember"], after: ["sunset", "ember", "sakura", "toronto"],
                                               catalog: catalog)
        XCTAssertEqual(new, ["sakura"], "only fantasy ids that were not owned before")
    }

    // MARK: Planter row

    func testPlanterRowShowsTheirNameplate() {
        let seed = makeSeed()
        var planter = UserProfile(id: seed.planterID!, handle: "riya", displayName: "Riya")
        planter.nameplateID = "aurora"
        let row = PlanterRow(seed: seed, planter: planter)
        XCTAssertEqual(row.nameplateID, "aurora")
        XCTAssertEqual(row.name, "Riya")
        XCTAssertTrue(row.subtitle.hasPrefix("Planted "))
        XCTAssertTrue(row.accessibilityLabel.contains("@riya"))
    }

    func testPlanterRowFallsBackToPlainWhileLoadingOrForSomeoneElse() {
        let seed = makeSeed()
        let loading = PlanterRow(seed: seed, planter: nil)
        XCTAssertNil(loading.nameplateID)
        XCTAssertTrue(loading.isLoading, "a skeleton while loading, no stand-in name")
        let failed = PlanterRow(seed: seed, planter: nil, failed: true)
        XCTAssertFalse(failed.isLoading)
        XCTAssertEqual(failed.name, PlanterRow.fallbackName, "never a blank name once the fetch failed")
        XCTAssertTrue(loading.subtitle.hasPrefix("Planted "))
        var stale = UserProfile(id: UUID(), handle: "other", displayName: "Other")
        stale.nameplateID = "ember"
        XCTAssertNil(PlanterRow(seed: seed, planter: stale).nameplateID, "a profile from another seed is ignored")
        var plain = UserProfile(id: seed.planterID!, handle: "riya", displayName: "Riya")
        plain.nameplateID = nil
        XCTAssertNil(PlanterRow(seed: seed, planter: plain).nameplateID)
    }

    // MARK: Helpers

    private func makeSeed() -> Seed {
        Seed(id: UUID(), planterID: UUID(), track: MockFixtures.fallbackTrack(for: MockFixtures.nearbyBlueprints[0]),
             message: nil, latitude: 43.66, longitude: -79.38,
             createdAt: .now.addingTimeInterval(-3 * 86_400), expiresAt: .now.addingTimeInterval(86_400),
             pickUpCount: 0, likeCount: 0, placeName: nil)
    }

    private func row(extra: String) throws -> PostgRESTBackend.ProfileRow {
        let json = #"{"id":"\#(UUID().uuidString)","handle":"riya","display_name":"Riya","created_at":"2026-10-01T12:00:00Z"\#(extra)}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(PostgRESTBackend.ProfileRow.self, from: Data(json.utf8))
    }
}

/// Badges ride inside the plate, right after the name, at both sizes.
@MainActor
final class NameplateBadgeLayoutTests: XCTestCase {
    private final class Box { var badge: CGRect = .null; var plate: CGRect = .null }

    private func layout(_ size: NameplateSize, width: CGFloat, name: String) -> Box {
        let box = Box()
        let view = NameplateView(nameplateID: nil, name: name, avatar: Color.gray, size: size, time: 0) {
            Color.red.frame(width: 15, height: 15)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { box.badge = $0 }
        }
        .frame(width: width)
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { box.plate = $0 }
        let host = UIHostingController(rootView: view.fixedSize(horizontal: false, vertical: true))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 200))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        window.isHidden = true
        return box
    }

    /// Writes plates with real badges to `TEST_RUNNER_MEADOW_NAMEPLATE_SHOTS`.
    func testCaptureBadgedPlates() throws {
        guard let folder = ProcessInfo.processInfo.environment["MEADOW_NAMEPLATE_SHOTS"] else {
            throw XCTSkip("Set TEST_RUNNER_MEADOW_NAMEPLATE_SHOTS to capture.")
        }
        let rows: [(String, String?, UserBadges)] = [
            ("official", "clouds", UserBadges(isOfficial: true, isCurator: false, size: 15, onDark: true)),
            ("plus-rank", "toronto", UserBadges(isOfficial: false, isCurator: false, plus: .plus, size: 15,
                                                onDark: true, rank: .bloom)),
            ("curator-founding", "aurora", UserBadges(isOfficial: false, isCurator: true, plus: .founding,
                                                      size: 15, onDark: true)),
            ("plain", nil, UserBadges(isOfficial: true, isCurator: false, size: 15, onDark: true)),
        ]
        let view = VStack(spacing: 12) {
            ForEach(rows, id: \.0) { row in
                NameplateView(nameplateID: row.1, name: "Lena Brooks", subtitle: "Planted 2 days ago",
                              avatar: Color.gray, size: .full, time: 0) { row.2 }
                NameplateView(nameplateID: row.1, name: "Lena Brooks", avatar: Color.gray,
                              size: .compact, time: 0) { row.2 }
                    .frame(width: 300)
            }
        }
        .padding(16)
        .frame(width: 392)
        .background(Color(white: 0.11))
        let host = UIHostingController(rootView: view)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 392, height: 760)
        window.windowLevel = .alert + 1
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(1.5))
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        try XCTUnwrap(image.pngData()).write(to: URL(fileURLWithPath: folder).appending(path: "nameplate-badges.png"))
        window.isHidden = true
    }

    /// The badge sits just after the name inside the plate, not at the
    /// trailing edge; a long name truncates and the badge stays inside.
    func testBadgeSitsBesideTheNameInsideThePlate() {
        for (size, width) in [(NameplateSize.full, CGFloat(360)), (.compact, CGFloat(300))] {
            let short = layout(size, width: width, name: "Ava")
            XCTAssertFalse(short.badge.isNull, "\(size): badge not laid out")
            XCTAssertEqual(short.plate.height, width * size.layout.height / size.layout.width, accuracy: 1)
            let x = short.badge.minX - short.plate.minX
            XCTAssertGreaterThan(x, size.layout.nameX, "\(size): badge must follow the name")
            XCTAssertLessThan(x, width / 2, "\(size): badge drifted to the trailing edge")
            XCTAssertTrue(short.plate.contains(short.badge), "\(size)")

            let long = layout(size, width: width, name: String(repeating: "Maximiliana ", count: 6))
            XCTAssertTrue(long.plate.insetBy(dx: -0.5, dy: -0.5).contains(long.badge), "\(size): long name pushed badge out")
        }
    }
}
