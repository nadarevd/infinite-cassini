import XCTest
import SwiftUI
@testable import Meadow

/// The "Add the Meadow cover" card and the playlist names it covers.
@MainActor
final class CoverOfferTests: XCTestCase {

    private func freshDefaults() -> UserDefaults {
        let name = "CoverOfferTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    func testExportDefaultNameHasNoEmDash() {
        let name = AppleMusicImportSheet.defaultPlaylistName
        check(!name.contains("\u{2014}"), "no em dash")
        check(name.contains("Meadow"), "names Meadow")
    }

    func testCardShowsOncePerPlaylist() {
        var ledger = CoverOfferLedger(defaults: freshDefaults())
        check(ledger.claim("pl-1"), "first time offers")
        check(!ledger.claim("pl-1"), "second time does not")
        check(ledger.claim("pl-2"), "another playlist still offers")
    }

    func testLegacyMyMeadowFlagCounts() {
        let defaults = freshDefaults()
        defaults.set(true, forKey: CoverOfferLedger.legacyMyMeadowKey)
        var ledger = CoverOfferLedger(defaults: defaults)
        check(!ledger.claim("pl-1", isMyMeadow: true), "0.3.0 offer is not repeated")
        check(ledger.claim("export.name.Road trip"), "exports are separate")
    }

    func testExportCoverKeys() {
        let new = AppleMusicImportSheet.coverKey(destination: .newPlaylist(name: "Walks"), name: "Walks")
        check(new == "export.name.Walks", "new playlist keyed by name")
    }

    func testCoverCarriesTitle() {
        check(MyMeadowCover(side: 100).title == MyMeadowPlaylist.name, "defaults to My Meadow")
        check(MyMeadowCover(side: 100, title: "Walks").title == "Walks", "takes the playlist name")
        check(MyMeadowCoverSaver.renderPNG(title: "Meadow Collected Seeds") != nil, "renders with a long title")
    }

    /// Writes the cover card and covers to `TEST_RUNNER_MEADOW_PLUS_SHOTS`.
    func testCaptureCoverCard() throws {
        guard let folder = ProcessInfo.processInfo.environment["MEADOW_PLUS_SHOTS"] else {
            throw XCTSkip("Set TEST_RUNNER_MEADOW_PLUS_SHOTS to capture.")
        }
        for (name, scheme) in [("light", ColorScheme.light), ("dark", .dark)] {
            let view = CoverOfferCard(title: AppleMusicImportSheet.defaultPlaylistName, save: {}, dismiss: {})
                .frame(width: 375)
                .background(Color(uiColor: .systemBackground))
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 3
            try XCTUnwrap(renderer.uiImage?.pngData()).write(to: URL(fileURLWithPath: "\(folder)/cover-card-\(name).png"))
        }
        for title in [MyMeadowPlaylist.name, AppleMusicImportSheet.defaultPlaylistName] {
            let data = try XCTUnwrap(MyMeadowCoverSaver.renderPNG(title: title))
            try data.write(to: URL(fileURLWithPath: "\(folder)/cover-\(title.replacingOccurrences(of: " ", with: "-")).png"))
        }
    }
}
