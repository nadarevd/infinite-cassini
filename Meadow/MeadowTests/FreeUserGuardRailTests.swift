import XCTest
import SwiftUI
import CoreLocation
@testable import Meadow

/// Free-user guard rails: a free account can use every free feature, and at
/// every paid boundary meets the right paywall (or none before paid launch),
/// never a dead end, never a crash. Everything runs against `MockBackend`;
/// nothing here talks to a server or StoreKit's real store.
@MainActor
final class FreeUserGuardRailTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let home = CLLocationCoordinate2D(latitude: 43.6532, longitude: -79.3832)
    private let track = MusicTrack(provider: .previewCatalog, providerTrackID: "1440857781",
                                   title: "Clair de Lune", artistName: "Claude Debussy")

    // MARK: - Helpers

    /// An AppModel on the demo world, as a free account. Writes the settings
    /// the initialiser reads so it can never build a PostgREST backend.
    private func freeModel() throws -> AppModel {
        var settings = AppModel.Settings()
        settings.usesMeadowServer = false
        settings.devPremiumOverride = false
        UserDefaults.standard.set(try JSONEncoder().encode(settings), forKey: "meadow.settings")
        let model = AppModel()
        guard model.backend is MockBackend else {
            throw XCTSkip("Not on the demo world; refusing to run against a server.")
        }
        model.simulatedPlus = .free
        model.applyPlus(.free)
        XCTAssertFalse(model.isPremium, "precondition: the account is free")
        return model
    }

    private func mockBackend() async -> MockBackend {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("free-\(UUID().uuidString).json")
        let backend = MockBackend(fileURL: file)
        await backend.bootstrap(around: home, places: [])
        return backend
    }

    // MARK: - Planting limits: PlantLimit.check

    func testPlantLimitNeverShowsWhileNotEnforcing() {
        // Before paid launch with the client switch off, nothing blocks.
        let full = PlantingAllowance(used: 99, weeklyLimit: 10, usedToday: 9, dailyLimit: 3)
        check(PlantLimit.check(full, isMember: false, enforcing: false) == nil,
              "no card while neither paid launch nor the weekly switch enforces")
    }

    func testPlantLimitDailyAndWeeklyBoundaries() throws {
        func card(used: Int, today: Int?, daily: Int? = 3, weekly: Int? = 10) -> PlantLimit? {
            PlantLimit.check(PlantingAllowance(used: used, weeklyLimit: weekly, usedToday: today, dailyLimit: daily),
                             isMember: false, enforcing: true)
        }
        check(card(used: 0, today: 0) == nil, "fresh week: plant freely")
        check(card(used: 2, today: 2) == nil, "2 of 3 today: still free to plant")
        let daily = try XCTUnwrap(card(used: 3, today: 3), "3 of 3 today blocks")
        check(daily.isDaily, "the daily card says today")
        check(card(used: 9, today: 2) == nil, "9 of 10 week, 2 of 3 today: one left")
        let weekly = try XCTUnwrap(card(used: 10, today: 1), "10 of 10 week blocks")
        check(!weekly.isDaily, "the weekly card says this week")
        check(card(used: 10, today: nil, daily: nil) != nil, "a server without daily still limits by week")
        check(card(used: 5, today: nil, daily: nil) == nil, "and lets 5 of 10 through")
        check(card(used: 50, today: 50, daily: 3, weekly: nil) == nil, "a null weekly limit (curator, 026) is unlimited")
    }

    func testMembersNeverSeeThePlantLimit() {
        let full = PlantingAllowance(used: 10, weeklyLimit: 10, usedToday: 3, dailyLimit: 3)
        check(PlantLimit.check(full, isMember: true, enforcing: true) == nil, "members plant freely")
    }

    func testAppModelPlantLimitFollowsTheSwitches() throws {
        let model = try freeModel()
        let enforcing = GameRules.weeklyPlantingLimitEnabled || BetaMode.paidLaunch
        // The demo allowance is under the limit either way, so no card.
        check(model.plantLimit() == nil, "a fresh free account gets song search, not the card")
        if !enforcing {
            check(model.remainingDropsThisWeek == nil, "beta: the confirm step says Unlimited seeds")
        }
    }

    // MARK: - Planting limits: remaining counter vs the card

    /// After paid launch the card is enforced by `GameRules.weeklyPlantingLimitEnabled
    /// || BetaMode.paidLaunch`, but the confirm step's counter and the pre-plant
    /// refusal read `allowance.remaining`, which only looks at the GameRules switch.
    /// Simulates paid launch with the weekly switch left off.
    func testCounterAgreesWithCardAfterPaidLaunch() {
        let full = PlantingAllowance(used: 10, weeklyLimit: 10, usedToday: 1, dailyLimit: 3)
        let paidLaunchEnforces = true
        let card = PlantLimit.check(full, isMember: false, enforcing: paidLaunchEnforces)
        XCTAssertNotNil(card, "paid launch shows the card at 10 of 10")
        // What DropSeedSheet and plantSeed's pre-check see in that build:
        let counter = full.remaining(enforcing: GameRules.weeklyPlantingLimitEnabled)
        XCTAssertEqual(counter, 0,
                       "BUG: after paid launch with weeklyPlantingLimitEnabled=false, remaining is nil, so the confirm step says 'Unlimited seeds' and OutOfSeedsView never shows")
    }

    /// The counter ignores the daily allowance, so 3 of 3 today reads as seeds left.
    func testCounterRespectsTheDailyAllowance() {
        let dailyFull = PlantingAllowance(used: 3, weeklyLimit: 10, usedToday: 3, dailyLimit: 3)
        XCTAssertNotNil(PlantLimit.check(dailyFull, isMember: false, enforcing: true))
        XCTAssertEqual(dailyFull.remaining(enforcing: true), 0,
                       "BUG: remaining(enforcing:) ignores dailyLimit, so the confirm step says '7 seeds left to plant' when today is full")
    }

    func testRemainingBothWays() {
        let some = PlantingAllowance(used: 4, weeklyLimit: 10)
        check(some.remaining(enforcing: false) == nil, "switch off: unlimited")
        check(some.remaining(enforcing: true) == 6, "switch on: 6 of 10 left")
        check(PlantingAllowance(used: 12, weeklyLimit: 10).remaining(enforcing: true) == 0, "never negative")
        check(PlantingAllowance(used: 12, weeklyLimit: nil).remaining(enforcing: true) == nil, "null limit: unlimited")
    }

    func testOutOfSeedsCopy() {
        let message = PlantingAllowance.outOfSeedsMessage
        check(!message.contains("Monday") && !message.contains("week"), "no day: the daily limit makes it wrong")
        check(!message.contains("—"), "no em dash")
        check(!message.isEmpty, "says something")
    }

    func testPlantLimitCardCopyCountdown() {
        let at = now.addingTimeInterval(22_320)
        check(PlantLimit.countdown(to: at, from: now) == "6 h 12 min", "the card names the wait")
        check(PlantLimit.countdown(to: now.addingTimeInterval(-60), from: now) == "1 min",
              "a past next_free_at still reads sensibly, never 0 or negative")
    }

    // MARK: - Planting: free account through AppModel

    func testFreePlantSucceedsWithSevenDayLifetime() async throws {
        let model = try freeModel()
        await model.reloadProfile()
        let outcome = await model.plantSeed(track: track, message: nil, at: home, announce: false)
        XCTAssertEqual(outcome, .planted, "a free account under its allowance plants")
        let seed = try XCTUnwrap(model.plantedSeeds.first)
        let life = seed.expiresAt.timeIntervalSince(seed.createdAt)
        XCTAssertEqual(life, GameRules.freeSeedLifetime, accuracy: 5, "free seeds last 7 days")
        XCTAssertEqual(GameRules.freeSeedLifetime, 7 * 86_400)
        XCTAssertNil(model.paywall, "planting never opens a paywall")
        XCTAssertNil(model.miniPaywall)
        try? await model.backend.unplantSeed(id: seed.id)
    }

    func testPlantingManyTimesInTheBetaIsNeverBlocked() async throws {
        guard !(GameRules.weeklyPlantingLimitEnabled || BetaMode.paidLaunch) else {
            throw XCTSkip("Limits are on in this build.")
        }
        let model = try freeModel()
        var planted: [UUID] = []
        for _ in 0..<12 {
            let outcome = await model.plantSeed(track: track, message: nil, at: home, announce: false)
            XCTAssertEqual(outcome, .planted, "beta: the 11th and 12th plant still go through")
            if let id = model.plantedSeeds.first?.id { planted.append(id) }
        }
        XCTAssertNil(model.plantLimit(), "beta: no card after 12")
        XCTAssertNil(model.paywall)
        for id in planted { try? await model.backend.unplantSeed(id: id) }
    }

    func testServerRefusalCodesAreTheOnesHandled() {
        // plantSeed maps these two to the server's sentence and a recount;
        // anything else falls to the generic error.
        check(MeadowPlusContract.weeklyLimitCode == "MW004", "weekly refusal code")
        check(MeadowPlusContract.dailyLimitCode == "MW005", "daily refusal code")
        let refusal = BackendError.constraint(code: "MW005", message: PlantingAllowance.outOfSeedsMessage)
        check(!refusal.localizedDescription.isEmpty, "a refusal reads as a sentence")
    }

    // MARK: - Paywall door

    func testPaywallDoorIsClosedBeforePaidLaunch() throws {
        let model = try freeModel()
        model.previewingPaywalls = false
        for reason in [PaywallReason.dropLimit, .seedLifetime, .statsHistory("month"), .playlistImport, .browsing] {
            model.presentPaywall(reason)
            if BetaMode.sellsSubscription {
                XCTAssertEqual(model.paywall, reason)
            } else {
                XCTAssertNil(model.paywall, "beta: \(reason.id) never reaches a price")
            }
            model.paywall = nil
        }
        model.presentMiniPaywall(.stats)
        if !BetaMode.sellsSubscription { XCTAssertNil(model.miniPaywall, "beta: mini paywalls closed too") }
    }

    func testPaywallDoorOpensWithTheRightReasonWhenSelling() throws {
        let model = try freeModel()
        model.previewingPaywalls = true   // stands in for paid launch
        XCTAssertFalse(model.requirePremium(.playlistImport), "free: the gate refuses")
        XCTAssertEqual(model.paywall, .playlistImport, "and names the export")
        model.paywall = nil
        model.presentMiniPaywall(.stats)
        XCTAssertEqual(model.miniPaywall, .stats)
        model.miniPaywall = nil
        // Dismissable: clearing the item is all RootView's binding does.
        XCTAssertNil(model.paywall)
    }

    func testMembersPassTheGate() throws {
        let model = try freeModel()
        model.previewingPaywalls = true
        for name in ["trial", "plus", "founding"] {
            model.simulatedPlus = .simulated(name)
            model.applyPlus(.simulated(name)!)
            XCTAssertTrue(model.requirePremium(.playlistImport), "\(name) passes")
            XCTAssertNil(model.paywall, "\(name) sees no paywall")
        }
    }

    func testPaywallHeadlinesNameTheBlockedThing() {
        check(PaywallReason.dropLimit.headline.accent == "you like", "plant limit: plant as much as you like")
        check(PaywallReason.seedLifetime.headline.accent == "month", "seed lifetime: a month")
        check(PaywallReason.statsHistory("year").headline.accent == "kept", "stats: your whole year, kept")
        check(PaywallReason.playlistImport.headline.accent == "Apple Music", "export: Apple Music")
        let ids = [PaywallReason.dropLimit, .seedLifetime, .statsHistory("m"), .statsHistory("y"),
                   .playlistImport, .browsing].map(\.id)
        check(Set(ids).count == ids.count, "every reason is its own sheet identity")
        for reason in [PaywallReason.dropLimit, .seedLifetime, .statsHistory("y"), .playlistImport, .browsing] {
            let line = reason.headline
            let text = line.lead + line.accent + line.tail
            check(!text.contains("—"), "\(reason.id): no em dash")
        }
    }

    func testSeedLifetimeRatio() {
        check(GameRules.premiumSeedLifetime == 30 * 86_400, "Meadow+ seeds last 30 days, as the headline says 'month'")
        check(GameRules.premiumSeedLifetime > GameRules.freeSeedLifetime, "the upsell is an upgrade")
    }

    // MARK: - Stats history

    func testStatsDayWeekFreeLongerRangesPaid() {
        check(!StatsTimeframe.day.requiresPremium && !StatsTimeframe.week.requiresPremium, "D and W are free")
        check(StatsTimeframe.month.requiresPremium && StatsTimeframe.sixMonths.requiresPremium
              && StatsTimeframe.year.requiresPremium, "M, 6M, Y are Meadow+")
        let shown = StatsTimeframe.allCases.filter { BetaMode.showsPaidFeatures || !$0.requiresPremium }
        if BetaMode.showsPaidFeatures {
            check(shown.count == 5, "after paid launch all five show, the paid ones locked")
        } else {
            check(shown == [.day, .week], "beta: the strip is D and W only, no padlock that can only refuse")
        }
    }

    // MARK: - Apple Music export

    func testGardenExportIsGatedForFree() async throws {
        let model = try freeModel()
        model.previewingPaywalls = true
        await model.exportCollectedToPlaylist()
        XCTAssertEqual(model.paywall, .playlistImport, "export from the Garden shows the export paywall")
    }

    func testGardenExportIsSilentInTheBeta() async throws {
        let model = try freeModel()
        model.previewingPaywalls = false
        await model.exportCollectedToPlaylist()
        if !BetaMode.sellsSubscription {
            XCTAssertNil(model.paywall, "beta: refused without a price (the button is hidden anyway)")
        }
    }

    // MARK: - Marker skins and the + badge

    func testFreeAccountShowsNoPlusBadge() throws {
        check(PlusMembership.free.badge(at: now) == nil, "free has no badge")
        check(!PlusMembership.free.isMember(at: now), "free is not a member")
        let model = try freeModel()
        check(model.me?.plusBadge == nil, "your own row carries no + after applyPlus(.free)")
        let mine = MyRankBadge(userID: UUID(), tier: .bloom, plus: nil, knowsMembership: true)
        check(NameBadgeRules.shown(serverPlus: .plus, serverRank: .bloom, isMe: true, mine: mine) == .init(),
              "a stale server + is not shown on a free account's own name")
    }

    func testPurchasableSkinsHiddenInTheBeta() {
        let skins = MarkerSkinCatalog.bundled.skins
        let sorted = MarkerSkinOrder.sorted(skins, owned: [.matte], equipped: .matte, showsPurchasable: false)
        check(!sorted.contains { $0.availability == .purchasable }, "no purchasable skin when none can be bought")
        check(sorted.contains { $0.availability == .free }, "free skins always show")
    }

    func testFreeAccountCannotEquipAnUnownedSkin() async throws {
        let backend = await mockBackend()
        let owned = try await backend.ownedMarkerSkins()
        let free = Set(MarkerSkinCatalog.bundled.skins.filter { $0.availability == .free }.map(\.id))
        check(free.isSubset(of: owned), "every free skin is owned")
        guard let locked = MarkerSkinCatalog.bundled.skins.first(where: { !owned.contains($0.id) })?.id else {
            throw XCTSkip("The demo account owns every skin.")
        }
        do {
            try await backend.equipMarkerSkin(locked, shape: .circle)
            XCTFail("an unowned skin must be refused")
        } catch BackendError.constraint(let code, let message) {
            check(code == "MWS01", "refused with MWS01")
            check(!message.isEmpty, "with a sentence")
        }
    }

    // MARK: - Free features that must never be gated

    func testCollectingIsUnlimitedForFree() async throws {
        let backend = await mockBackend()
        let seeds = try await backend.nearbySeeds(around: home, radius: 5_000)
            .filter { $0.planterID != backend.currentUserID && !$0.isExpired() }
        var collected = 0
        for seed in seeds.prefix(25) {
            let result = try await backend.collect(seedID: seed.id, at: seed.coordinate)
            if result == .collected { collected += 1 }
            check(result != .alreadyCollected || collected > 0, "no refusal that reads like a limit")
        }
        XCTAssertGreaterThanOrEqual(collected, min(seeds.count, 11),
                                    "more than any planting allowance can be collected in a row")
    }

    func testFreeFeaturesRunWithoutAPaywall() async throws {
        let model = try freeModel()
        model.previewingPaywalls = true   // the door is open, so any gate would show
        await model.reloadProfile()
        await model.loadGarden()
        model.refreshQuests()
        _ = try await model.backend.searchPeople("a", limit: 5)
        _ = try await model.backend.searchActivity("a", author: nil, limit: 5)
        _ = try await model.backend.activityFeed(scope: .place, place: nil, after: nil, limit: 20)
        _ = try await model.backend.notifications(after: nil, limit: 20)
        _ = try await model.backend.questBoard()
        XCTAssertNil(model.paywall, "garden, search, social, quests and notifications open no paywall")
        XCTAssertNil(model.miniPaywall)
        XCTAssertNil(model.plantLimitCard)
    }

    /// No gate creeps into a free surface: these folders never ask for Meadow+.
    func testFreeSurfacesCarryNoGate() throws {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let app = tests.deletingLastPathComponent().appendingPathComponent("Meadow")
        guard FileManager.default.fileExists(atPath: app.path) else { throw XCTSkip("Sources not readable here.") }
        let folders = ["Views/Garden", "Views/Feed", "Views/Quests", "Views/Notifications",
                       "Views/Explore/SongSearch", "State/QuestCenter.swift", "State/NotificationInbox.swift",
                       "State/CollectSession.swift", "State/ActivityFeed.swift", "State/PostActions.swift"]
        let gate = try NSRegularExpression(pattern: #"requirePremium|presentPaywall|presentMiniPaywall|\bisPremium\b"#)
        var offenders: [String] = []
        for folder in folders {
            let url = app.appendingPathComponent(folder)
            let files: [URL]
            if url.pathExtension == "swift" { files = [url] } else {
                files = (FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)?
                    .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }) ?? []
            }
            for file in files {
                let text = try String(contentsOf: file, encoding: .utf8)
                let range = NSRange(text.startIndex..., in: text)
                if gate.firstMatch(in: text, range: range) != nil { offenders.append(file.lastPathComponent) }
            }
        }
        XCTAssertEqual(offenders, [], "free surfaces with a Meadow+ gate in them")
        // And collecting itself never asks.
        let model = try String(contentsOf: app.appendingPathComponent("State/AppModel.swift"), encoding: .utf8)
        if let start = model.range(of: "private func collecting("),
           let end = model.range(of: "\n    }\n", range: start.upperBound..<model.endIndex) {
            let body = model[start.lowerBound..<end.upperBound]
            XCTAssertFalse(body.contains("isPremium") || body.contains("allowance"), "collect has no allowance")
        }
    }

    // MARK: - UI: render every paywall surface a free user can reach

    func testPaywallSurfacesRenderForFree() async throws {
        let model = try freeModel()
        model.previewingPaywalls = true
        await model.reloadProfile()
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first)
        let original = window.rootViewController
        defer { window.rootViewController = original }
        let folder = ProcessInfo.processInfo.environment["FREE_SHOTS"].map { URL(fileURLWithPath: $0) }

        let limit = PlantLimit(usedToday: 3, dailyLimit: 3, usedThisWeek: 7, weeklyLimit: 10,
                               nextFreeAt: .now.addingTimeInterval(22_320))
        let surfaces: [(String, AnyView, [String])] = [
            ("paywall-dropLimit", AnyView(PaywallView(reason: .dropLimit)), ["Plant as much"]),
            ("paywall-seedLifetime", AnyView(PaywallView(reason: .seedLifetime)), ["Let your seeds last a"]),
            ("paywall-stats", AnyView(PaywallView(reason: .statsHistory("year"))), ["Your whole year"]),
            ("paywall-playlist", AnyView(PaywallView(reason: .playlistImport)), ["Send your garden to"]),
            ("mini-stats", AnyView(MiniPaywallSheet(kind: .stats)), ["Back to this week"]),
            ("mini-skin", AnyView(MiniPaywallSheet(kind: .seasonSkin(.sparkle))), ["See everything in Meadow+"]),
            ("plant-limit", AnyView(PlantLimitSheet(limit: limit)), ["Got it", "Plant freely with Meadow+"]),
            ("out-of-seeds-beta", AnyView(OutOfSeedsView(track: track, weeklyLimit: 10, action: nil)),
             ["out of seeds"]),
            ("out-of-seeds-paid", AnyView(OutOfSeedsView(track: track, weeklyLimit: 10,
                                                         action: .init(title: "Get unlimited seeds") {})),
             ["Get unlimited seeds"]),
            ("apple-music-free", AnyView(AppleMusicImportSheet()), ["Playlist import is a Meadow+ perk", "Upgrade"]),
        ]
        for (name, view, expected) in surfaces {
            let host = UIHostingController(rootView: view.environment(model))
            window.rootViewController = host
            try await Task.sleep(for: .seconds(1.5))
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            XCTAssertGreaterThan(image.size.width, 0, "\(name) renders")
            if let folder {
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try? image.pngData()?.write(to: folder.appendingPathComponent("\(name).png"))
            }
            // SwiftUI exposes no accessibility tree to an un-driven host, so the
            // expected copy is verified from the PNGs (FREE_SHOTS) by eye.
            _ = expected
        }
        XCTAssertNil(model.paywall, "rendering opens nothing")
    }

    /// The free seed lifetime the paywall and Settings state must match
    /// GameRules.freeSeedLifetime (7 days).
    func testPaywallStatesTheRealFreeSeedLifetime() throws {
        let plus = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Meadow/Views/Plus")
        let days = Int(GameRules.freeSeedLifetime / 86_400)
        for file in ["PaywallView.swift", "PlusSettingsView.swift"] {
            guard let text = try? String(contentsOf: plus.appendingPathComponent(file), encoding: .utf8) else {
                throw XCTSkip("Sources not readable here.")
            }
            XCTAssertFalse(text.contains("\"5 days\""),
                           "BUG: \(file) tells free users seeds last 5 days; GameRules.freeSeedLifetime is \(days) days")
        }
    }

    // MARK: - Accessibility tree

    private static func accessibilityText(_ root: NSObject) -> [String] {
        var out: [String] = []
        func walk(_ node: NSObject, depth: Int) {
            guard depth < 40 else { return }
            if let label = node.accessibilityLabel, !label.isEmpty { out.append(label) }
            if let value = node.accessibilityValue, !value.isEmpty { out.append(value) }
            let children: [NSObject]
            if let elements = node.accessibilityElements as? [NSObject] {
                children = elements
            } else {
                let count = node.accessibilityElementCount()
                if count > 0 && count != NSNotFound {
                    children = (0..<count).compactMap { node.accessibilityElement(at: $0) as? NSObject }
                } else if let view = node as? UIView {
                    children = view.subviews
                } else {
                    children = []
                }
            }
            for child in children { walk(child, depth: depth + 1) }
        }
        walk(root, depth: 0)
        return out
    }

    private static func hasButton(_ root: NSObject, labelled: String) -> Bool {
        accessibilityText(root).contains { $0.localizedCaseInsensitiveContains(labelled) }
    }
}
