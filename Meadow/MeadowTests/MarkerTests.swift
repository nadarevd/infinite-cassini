import XCTest
import SwiftUI
@testable import Meadow

/// Figma `Meadow/Markers`: the silhouette's construction points, badge
/// priority and slots, state composition, the skin catalogue and its IDs.
final class MarkerTests: XCTestCase {

    private func near(_ lhs: CGPoint, _ rhs: CGPoint, _ tolerance: CGFloat = 0.02) -> Bool {
        abs(lhs.x - rhs.x) <= tolerance && abs(lhs.y - rhs.y) <= tolerance
    }

    // MARK: - Geometry (01)

    func testCircleTaperLeavesTheBodyWhereFigmaSays() {
        let left = MarkerGeometry.taperStart(.circle, right: false)
        let right = MarkerGeometry.taperStart(.circle, right: true)
        check(near(left.point, CGPoint(x: 8.57, y: 42.39)), "left taper starts at (8.57, 42.39)")
        check(near(right.point, CGPoint(x: 39.43, y: 42.39)), "right taper starts at (39.43, 42.39)")
        // Figma's exported path: the first handle at (33.68, 47.21), 7.5 pt along the tangent.
        check(near(right.handle, CGPoint(x: 33.68, y: 47.21)), "right handle matches the export")
        check(near(left.handle, CGPoint(x: 14.32, y: 47.21)), "left handle mirrors it")
    }

    func testSquareTaperLeavesTheCornerArcsAt70Degrees() {
        let right = MarkerGeometry.taperStart(.square, right: true)
        check(near(right.point, CGPoint(x: 37.45, y: 45.22)), "square leaves its corner arc at (37.45, 45.22)")
        check(near(right.handle, CGPoint(x: 31.81, y: 47.27)), "with a 6 pt handle, as exported")
    }

    func testSilhouetteFillsTheBoxAndEndsAtTheTerminal() {
        for shape in MarkerShape.allCases {
            let bounds = MarkerGeometry.silhouette(shape).boundingRect
            check(abs(bounds.maxY - 66) < 0.01, "\(shape): terminal bottom at y 66")
            check(abs(bounds.midX - 24) < 0.01, "\(shape): symmetric about x 24")
        }
        check(abs(MarkerGeometry.silhouette(.circle).boundingRect.minY) < 0.01, "circle top at y 0")
        check(abs(MarkerGeometry.silhouette(.circle).boundingRect.width - 48) < 0.01, "circle 48 wide")
        check(abs(MarkerGeometry.silhouette(.square).boundingRect.minY - 2) < 0.01, "square top at y 2")
        check(near(MarkerGeometry.point(onTerminalAt: -45), CGPoint(x: 26.83, y: 59.17)),
              "the neck joins the terminal at 45°")
    }

    func testSilhouetteIsOneContourThatHoldsTheNeckAndTerminal() {
        let path = MarkerGeometry.silhouette(.circle)
        check(path.contains(CGPoint(x: 24, y: 55)), "neck centre is inside")
        check(!path.contains(CGPoint(x: 21.5, y: 55)), "the neck is 4 pt wide")
        check(path.contains(MarkerGeometry.anchor), "the anchor is inside the terminal")
        check(!path.contains(CGPoint(x: 6, y: 50)), "nothing outside the taper")
    }

    func testAnchorAndSelection() {
        check(MarkerGeometry.anchorUnit == UnitPoint(x: 0.5, y: 62.0 / 66), "anchor is the terminal centre")
        check(abs(MarkerGeometry.selectedScale * 48 - 56) < 0.001, "selection is 48 → 56")
        check(near(MarkerGeometry.curatorMarkCentre, CGPoint(x: 3.33, y: 16.48)), "curator glyph on the ring at 200°")
        check(near(MarkerGeometry.badgeSlots[1], MarkerGeometry.point(onCircleOf: 24, degrees: 5), 0.05),
              "slot B is 5° below 3 o'clock")
    }

    // MARK: - States and badges (03)

    func testBadgePriorityAndTheTwoSlotLimit() {
        check(MarkerState().badges.isEmpty, "no state, no badge")
        check(MarkerState(isLiked: true).badges == [.liked], "one badge goes in slot A")
        check(MarkerState(isOwned: true, isLiked: true).badges == [.owned, .liked], "owned before liked")
        check(MarkerState(isExpiring: true, isOwned: true, isLiked: true).badges == [.expiring, .owned],
              "expiring first, at most two, liked dropped")
        check(MarkerState(isExpiring: true, isLiked: true).badges == [.expiring, .liked], "expiring before liked")
    }

    func testCollectedFadesTheBodyOnly() {
        check(MarkerState(isCollected: true).bodyOpacity == 0.5, "collected is opacity 0.5")
        check(MarkerState().bodyOpacity == 1, "uncollected is opaque")
        check(MarkerState(isCollected: true, isLiked: true).badges == [.liked], "a collected marker keeps its badges")
    }

    func testStateFromASeed() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let mine = UUID()
        var seed = Seed(id: UUID(), planterID: mine, track: .withheld, latitude: 0, longitude: 0,
                        createdAt: now, expiresAt: now.addingTimeInterval(GameRules.expiringSoonWindow))
        seed.isLikedByMe = true
        let state = MarkerState(seed: seed, viewer: mine, now: now)
        check(state.isExpiring, "inside the window is expiring")
        check(state.isOwned, "your own seed is owned")
        check(state.isLiked, "liked carries over")
        check(!MarkerState(seed: seed, viewer: UUID(), now: now).isOwned, "somebody else's is not")
        check(!MarkerState(seed: seed, viewer: nil, now: now).isOwned, "signed out owns nothing")
        seed.expiresAt = now.addingTimeInterval(GameRules.expiringSoonWindow + 1)
        check(!MarkerState(seed: seed, viewer: mine, now: now).isExpiring, "outside the window is not")
        seed.expiresAt = now.addingTimeInterval(-1)
        check(!MarkerState(seed: seed, viewer: mine, now: now).isExpiring, "an expired seed is not expiring")
    }

    // MARK: - Catalogue and IDs

    /// Quests grant skins by these strings, and 029 + 031 seed the same list.
    /// Changing one breaks granted rewards: this test is the contract.
    static let publishedIDs = ["matte", "glossy", "metallic-gold", "brushed-silver", "polished-chrome",
                               "liquid-glass", "frosted-glass", "iridescent", "eldertree",
                               "sparkle", "cherry-blossom", "vinyl"]

    func testTheBundledCatalogueDecodesWithThePublishedIDs() throws {
        let url = try XCTUnwrap(Bundle(for: AppModel.self).url(forResource: "MarkerSkins", withExtension: "json"))
        let catalog = try JSONDecoder().decode(MarkerSkinCatalog.self, from: Data(contentsOf: url))
        check(catalog.skins.map(\.id.rawValue) == Self.publishedIDs, "the published IDs, in order")
        check(catalog.skins.filter { $0.availability != .edition }.count == 11, "eleven skins plus the edition")
        for skin in catalog.skins {
            check(!skin.chassis.fills.isEmpty, "\(skin.id.rawValue) has a chassis")
            let colours = skin.chassis.fills.flatMap(\.stops).map(\.color) + skin.chassis.dropShadows.map(\.color)
            let hex = #"^#([0-9A-F]{6}|[0-9A-F]{8})$"#
            check(colours.allSatisfy { $0.range(of: hex, options: .regularExpression) != nil },
                  "\(skin.id.rawValue) colours are #RRGGBB(AA)")
        }
        let byID = Dictionary(uniqueKeysWithValues: catalog.skins.map { ($0.id, $0) })
        check(byID[.cherryBlossom]?.animation == .petals, "cherry blossom drops petals")
        check(byID[.sparkle]?.animation == .sparkle, "sparkle blooms")
        check(byID[.vinyl]?.animation == .record, "vinyl plays the record")
        check(byID[.eldertree]?.animation == .rustle, "eldertree rustles")
        check(byID[.eldertree]?.availability == .earned, "eldertree is earned, not free")
        check(byID[.vinyl]?.availability == .edition, "vinyl stays a limited edition")
        check(catalog.skins.allSatisfy { $0.decoration != "DecoCollab" }, "no collab decoration left")
    }

    func testVinylIsADiscOnTheCircleAndASleeveOnTheSquare() {
        let vinyl = MarkerSkin.vinyl.definition
        check(vinyl.artworkRect(.circle) == CGRect(x: 10, y: 10, width: 28, height: 28), "a 28 pt label")
        check(vinyl.artworkRect(.square) == MarkerGeometry.squareArtwork, "the sleeve shows the full cover")
        check(vinyl.chassis(for: .square) != vinyl.chassis(for: .circle), "the square is a sleeve, not a disc")
        let matte = MarkerSkin.matte.definition
        check(matte.artworkRect(.circle) == MarkerGeometry.circleArtwork, "other skins keep the 40 pt artwork")
        check(matte.chassis(for: .square) == matte.chassis, "and one chassis for both shapes")
    }

    func testCatalogueToleratesAServerSkinItDoesNotKnow() {
        check(MarkerSkin(rawValue: "from-the-future").definition.id == .matte, "an unknown skin draws as Matte")
    }

    func testTodaysSkinsMapToTheirNewIDs() throws {
        check(MarkerSkin(rawValue: "classic") == .matte, "classic → matte")
        check(MarkerSkin(rawValue: "gold") == .metallicGold, "gold → metallic-gold")
        check(MarkerSkin(rawValue: "neon") == .liquidGlass, "neon → liquid-glass")
        check(MarkerSkin(rawValue: "vinyl") == .vinyl, "vinyl is vinyl again")
        check(MarkerSkin(rawValue: "vinyl-edition") == .vinyl, "vinyl-edition → vinyl")
        check(MarkerSkin(rawValue: "collab-playful") == .sparkle, "collab-playful → sparkle")
        check(MarkerSkin(rawValue: "premium-minimal") == .eldertree, "premium-minimal → eldertree")
        let decoded = try JSONDecoder().decode([MarkerSkin].self,
                                                from: Data(#"["gold","glossy","collab-playful"]"#.utf8))
        check(decoded == [.metallicGold, .glossy, .sparkle], "saved data with old IDs decodes to the new ones")
        let encoded = try String(data: JSONEncoder().encode(MarkerSkin.metallicGold), encoding: .utf8)
        check(encoded == #""metallic-gold""#, "encodes as a bare string")
    }

    func testCatalogueColours() {
        check(Color(markerHex: "#FF000080") == Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 128.0 / 255),
              "#RRGGBBAA")
        check(Color(markerHex: "#00FF00") == Color(.sRGB, red: 0, green: 1, blue: 0, opacity: 1), "#RRGGBB is opaque")
        check(Color(markerHex: "nonsense") == .clear, "a bad colour is clear, not a crash")
    }

    // MARK: - Motion (05)

    func testSkinMotionOnlyWhenAllowed() {
        check(MarkerMotion.mayPlay(reduceMotion: false, scenePhase: .active, lowPower: false), "plays normally")
        check(!MarkerMotion.mayPlay(reduceMotion: true, scenePhase: .active, lowPower: false), "not with Reduce Motion")
        check(!MarkerMotion.mayPlay(reduceMotion: false, scenePhase: .background, lowPower: false),
              "not in the background")
        check(!MarkerMotion.mayPlay(reduceMotion: false, scenePhase: .active, lowPower: true), "not in Low Power Mode")
        check(MarkerSkin.retiredID(for: .eldertree) == "premium-minimal"
              && MarkerSkin.retiredID(for: .sparkle) == "collab-playful"
              && MarkerSkin.retiredID(for: .vinyl) == "vinyl-edition"
              && MarkerSkin.retiredID(for: .matte) == nil, "equip falls back to the pre-031 ID")
        check(MarkerMotion.petals.count == 8, "eight petals")
        check(MarkerMotion.petalLife <= MarkerMotion.duration(of: .petals), "a petal cycle fits its loop")
        check(MarkerMotion.petals.contains { $0.start.x < MarkerGeometry.bodyCentre.x } && MarkerMotion.petals.contains { $0.start.x > MarkerGeometry.bodyCentre.x }, "petals fall on both sides")
        check(MarkerMotion.sparkles.count == 6, "six sparkles, never more")
        check(MarkerMotion.sparkleLife <= MarkerMotion.duration(of: .sparkle), "a bloom fits its loop")
        check(!MarkerMotion.sparkles.contains { hypot($0.start.x - MarkerGeometry.badgeSlots[0].x,
                                                      $0.start.y - MarkerGeometry.badgeSlots[0].y) < 8 },
              "no sparkle over badge slot A")
        let rustle = MarkerMotion.rustle.map(\.duration).reduce(0, +)
        check(abs(rustle - 0.9) < 0.001 && MarkerMotion.rustle.last?.angle == 0, "rustle settles at 0 each 0.9 s cycle")
        check(MarkerMotion.rustle.allSatisfy { abs($0.angle) <= 9 }, "the canopy turns 9° at most")
        for animation in [MarkerAnimation.petals, .sparkle, .record, .rustle] {
            check(MarkerMotion.duration(of: animation) <= 1.4, "\(animation) loops briskly")
        }
    }

    @MainActor
    func testOneSkinAnimationAtATime() {
        let stage = MarkerMotionStage()
        let first = stage.begin()
        let second = stage.begin()
        check(first != second && stage.current == second, "a new animation takes the stage from the old one")
    }

    // MARK: - Picker (11)

    func testPickerOrderOwnedThenLockedByRarity() {
        let skins = MarkerSkinCatalog.bundled.skins
        let order = MarkerSkinOrder.sorted(skins, owned: [.matte, .glossy, .sparkle], equipped: .sparkle,
                                           showsPurchasable: false).map(\.id)
        let other = MarkerSkinOrder.sorted(skins, owned: [.matte, .glossy, .sparkle], equipped: .matte,
                                           showsPurchasable: false).map(\.id)
        check(order == other && Set(order.prefix(3)) == [.matte, .glossy, .sparkle], "owned first; equipping never moves a tile")
        check(!order.contains(.metallicGold), "purchasable skins stay hidden in the beta")
        check(order.suffix(2) == [.cherryBlossom, .vinyl], "locked by rarity, the edition last")
        let rare = order.firstIndex(of: .frostedGlass) ?? 0, epic = order.firstIndex(of: .iridescent) ?? 0
        check(rare < epic, "rare before epic")
        let all = MarkerSkinOrder.sorted(skins, owned: [], equipped: .matte, showsPurchasable: true)
        check(all.count == skins.count, "everything shows when paid features do")
    }

    // MARK: - Mock backend (029)

    @MainActor
    func testTheDemoWorldOnlyEquipsOwnedSkins() async throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("marker-tests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let backend = MockBackend(fileURL: file)
        let owned = try await backend.ownedMarkerSkins()
        check(owned.isSuperset(of: [.matte, .glossy]), "everyone owns the free skins")
        check(!owned.contains(.eldertree), "eldertree is earned, not free")
        check(!owned.contains(.cherryBlossom), "an earned skin is not owned until granted")
        do {
            try await backend.equipMarkerSkin(.cherryBlossom, shape: .circle)
            XCTFail("equipping a skin you don't own must fail")
        } catch BackendError.constraint(let code, _) {
            check(code == "MWS01", "refused with MWS01")
        }
        try await backend.equipMarkerSkin(.glossy, shape: .square)
        let mine = try await backend.currentProfile()
        check(mine.markerSkin == .glossy && mine.markerShape == .square, "an owned skin equips with its shape")
    }
}
