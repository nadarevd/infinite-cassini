import XCTest
import SwiftUI
@testable import Meadow

/// The Settings redesign (Figma `Meadow/Settings`, notes 782:3165): the
/// home's groups, and the cosmetics pickers' galleries, status and button.
@MainActor
final class SettingsStructureTests: XCTestCase {

    // MARK: Home

    func testHomeGroupsMatchTheInformationArchitecture() {
        XCTAssertEqual(SettingsHome.groups.map(\.title), [nil, "Play", "You", "Display", "Meadow"])
        XCTAssertEqual(SettingsHome.groups.map(\.items), [
            [.plus],
            [.music, .planting, .notifications],
            [.account, .profile, .cosmetics, .privacy],
            [.appearance],
            [.invite, .help, .legal],
        ])
    }

    func testEveryItemAppearsOnceWithATitleAndIcon() {
        let items = SettingsHome.groups.flatMap(\.items)
        XCTAssertEqual(Set(items), Set(SettingsItem.allCases))
        XCTAssertEqual(items.count, SettingsItem.allCases.count)
        for item in items {
            XCTAssertFalse(item.title.isEmpty)
            XCTAssertNotNil(UIImage(named: "settings-\(item.icon.rawValue)"), "\(item) icon is bundled")
        }
    }

    func testEveryTileIconIsBundled() {
        for icon in SettingsIcon.allCases {
            XCTAssertNotNil(UIImage(named: "settings-\(icon.rawValue)"), icon.rawValue)
        }
        XCTAssertNotNil(UIImage(named: "MarkerPreviewMap"))
    }

    func testCopyHasNoEmDashesOrForever() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Meadow/Views")
        let files = ["Settings/SettingsPages.swift", "Settings/CosmeticsSettingsView.swift",
                     "Settings/CosmeticPickerScaffold.swift", "Settings/SettingsComponents.swift",
                     "SettingsView.swift"]
        for file in files {
            let text = try String(contentsOf: root.appending(path: file), encoding: .utf8)
            // Only user-facing strings: lines with a Text, Label or title.
            for line in text.split(separator: "\n") where line.contains("Text(\"") || line.contains("title: \"") {
                XCTAssertFalse(line.contains("\u{2014}"), "\(file): \(line)")
                XCTAssertFalse(line.lowercased().contains("forever"), "\(file): \(line)")
            }
        }
    }

    /// Meadow's X and Discord are plain links: no quest, no XP.
    func testCommunityLinksPointAtMeadowsPages() {
        XCTAssertEqual(SettingsCommunity.x.absoluteString, "https://x.com/themeadowapp")
        XCTAssertEqual(SettingsCommunity.discord.absoluteString, "https://discord.com/invite/3eS82jc6uR")
    }

    // MARK: Cosmetics grid and tiles

    func testGridDropsColumnsAtTheAccessibilitySizes() {
        XCTAssertEqual(CosmeticGrid.columnCount(.large), 3)
        XCTAssertEqual(CosmeticGrid.columnCount(.xxxLarge), 3)
        XCTAssertEqual(CosmeticGrid.columnCount(.accessibility1), 2)
        XCTAssertEqual(CosmeticGrid.columnCount(.accessibility3), 1)
        XCTAssertEqual(CosmeticGrid.columnCount(.accessibility5), 1)
    }

    func testTileLabelsNeverRestOnColour() {
        XCTAssertEqual(CosmeticTile<EmptyView>.accessibilityLabel(name: "Golden Hour", isSelected: true, isWearing: true,
                                                                  lock: nil, hint: nil),
                       "Golden Hour, selected, wearing")
        XCTAssertEqual(CosmeticTile<EmptyView>.accessibilityLabel(name: "Starfield", isSelected: false, isWearing: false,
                                                                  lock: .locked, hint: "Walk 50 km"),
                       "Starfield, locked. Walk 50 km")
        XCTAssertEqual(CosmeticTile<EmptyView>.accessibilityLabel(name: "Metallic Gold", isSelected: false,
                                                                  isWearing: false, lock: .plus, hint: nil),
                       "Metallic Gold, part of Meadow+")
    }

    func testActionTitles() {
        XCTAssertEqual(CosmeticAction.use.title, "Use")
        XCTAssertEqual(CosmeticAction.locked.title, "Use")
        XCTAssertFalse(CosmeticAction.locked.isEnabled)
        XCTAssertEqual(CosmeticAction.seePlus.title, "See Meadow+")
        XCTAssertTrue(CosmeticAction.seePlus.isEnabled)
        XCTAssertFalse(CosmeticAction.wearing.isEnabled)
    }

    // MARK: Nameplates

    private let catalog = NameplateStore.bundled

    func testNameplateGalleriesAreFreeThenToEarn() {
        let galleries = NameplatePickerLogic.galleries(catalog)
        XCTAssertEqual(galleries.map(\.title), ["Free", "To earn"])
        XCTAssertEqual(galleries[0].sections.map(\.group), [.weather, .nature, .city])
        XCTAssertEqual(galleries[1].sections.map(\.group), [.fantasy])
        XCTAssertTrue(galleries[0].sections.flatMap(\.items).allSatisfy { $0.availability == .free })
    }

    func testNameplateActionAndStatus() throws {
        let toronto = try XCTUnwrap(catalog.first { $0.id == "toronto" })
        let ember = try XCTUnwrap(catalog.first { $0.id == "ember" })
        XCTAssertEqual(NameplatePickerLogic.action(for: toronto, focusedNone: false, owned: [], equipped: nil), .use)
        XCTAssertEqual(NameplatePickerLogic.action(for: toronto, focusedNone: false, owned: [], equipped: "toronto"), .wearing)
        XCTAssertEqual(NameplatePickerLogic.action(for: ember, focusedNone: false, owned: [], equipped: nil), .locked)
        XCTAssertEqual(NameplatePickerLogic.action(for: ember, focusedNone: false, owned: ["ember"], equipped: nil), .use)
        XCTAssertEqual(NameplatePickerLogic.action(for: nil, focusedNone: true, owned: [], equipped: "toronto"), .use)
        XCTAssertEqual(NameplatePickerLogic.action(for: nil, focusedNone: true, owned: [], equipped: nil), .wearing)
        XCTAssertEqual(NameplatePickerLogic.status(toronto, owned: []), "Free")
        XCTAssertEqual(NameplatePickerLogic.status(ember, owned: ["ember"]), "Earned")
        XCTAssertEqual(NameplatePickerLogic.status(nil, owned: []), "No nameplate")
    }

    func testEveryNameplateHasATileFocus() {
        for item in catalog {
            XCTAssertNotNil(NameplateTileArt.focal[item.id], "\(item.id) has a landmark position")
        }
    }

    // MARK: Map markers

    private var skins: [MarkerSkinDefinition] { MarkerSkinCatalog.bundled.skins }

    func testMarkerSectionsByHowTheyAreHad() {
        let sections = MarkerSkinPickerLogic.sections(skins, owned: [.matte, .glossy, .sparkle], showsPurchasable: true)
        XCTAssertEqual(sections.map(\.kind), [.yours, .earn, .plus, .edition])
        XCTAssertEqual(Set(sections[0].skins.map(\.id)), [.matte, .glossy, .sparkle])
        XCTAssertFalse(sections[1].skins.contains { $0.id == .sparkle })
        XCTAssertTrue(sections[2].skins.allSatisfy { $0.availability == .purchasable })
    }

    func testMeadowPlusSkinsAreNotPromisedBeforeLaunch() {
        let sections = MarkerSkinPickerLogic.sections(skins, owned: [.matte, .glossy], showsPurchasable: false)
        XCTAssertFalse(sections.map(\.kind).contains(.plus))
    }

    func testLockedPlusSkinOpensThePaywallOnlyWhileOnSale() throws {
        let gold = try XCTUnwrap(skins.first { $0.availability == .purchasable })
        XCTAssertEqual(MarkerSkinPickerLogic.action(for: gold, shape: .circle, owned: [.matte], equipped: .matte,
                                                    equippedShape: .circle, sellsPlus: true), .seePlus)
        XCTAssertEqual(MarkerSkinPickerLogic.action(for: gold, shape: .circle, owned: [.matte], equipped: .matte,
                                                    equippedShape: .circle, sellsPlus: false), .locked)
    }

    func testMarkerActionForOwnedAndWorn() throws {
        let matte = try XCTUnwrap(skins.first { $0.id == .matte })
        XCTAssertEqual(MarkerSkinPickerLogic.action(for: matte, shape: .circle, owned: [.matte], equipped: .matte,
                                                    equippedShape: .circle, sellsPlus: false), .wearing)
        XCTAssertEqual(MarkerSkinPickerLogic.action(for: matte, shape: .square, owned: [.matte], equipped: .matte,
                                                    equippedShape: .circle, sellsPlus: false), .use,
                       "a new shape is something to put on")
        XCTAssertEqual(MarkerSkinPickerLogic.status(matte, owned: [.matte]), "Common · Yours")
    }
}
