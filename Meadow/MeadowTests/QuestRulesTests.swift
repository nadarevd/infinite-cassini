import XCTest
import UIKit
@testable import Meadow

/// The quest rules. They live twice, here and in sheepjet's
/// `028_quests.sql`; the numbers below are the ones its SQL checks pin.
final class QuestRulesTests: XCTestCase {

    private let utc: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .gmt
        return calendar
    }()

    private func date(_ text: String) -> Date {
        (try? Date(text, strategy: .iso8601)) ?? .distantPast
    }

    // MARK: - Levels

    func testXPPerLevel() {
        check(QuestLevels.xpForLevel(1) == 100, "level 1 to 2 takes 100")
        check(QuestLevels.xpForLevel(2) == 125, "level 2 to 3 takes 125")
        check(QuestLevels.xpForLevel(23) == 650, "level 23 to 24 takes 650, as the frames draw it")
        check(QuestLevels.xpForLevel(49) == 1300, "level 49 to 50 takes 1,300")
    }

    func testLevelMath() {
        check(QuestLevels.totalXP(toReach: 1) == 0, "level 1 needs nothing")
        check(QuestLevels.totalXP(toReach: 3) == 225, "level 3 at 225")
        check(QuestLevels.totalXP(toReach: 23) == 7975, "level 23 at 7,975")
        check(QuestLevels.totalXP(toReach: 50) == 34_300, "the cap at 34,300")
        check(QuestLevels.level(forXP: 0) == 1, "0 XP is level 1")
        check(QuestLevels.level(forXP: 99) == 1, "99 XP is still level 1")
        check(QuestLevels.level(forXP: 100) == 2, "100 XP is level 2")
        check(QuestLevels.level(forXP: 34_299) == 49, "one short of the cap is 49")
        check(QuestLevels.level(forXP: 1_000_000) == 50, "nothing past 50")
        for xp in stride(from: 0, through: 40_000, by: 37) {
            let level = QuestLevels.level(forXP: xp)
            check(QuestLevels.totalXP(toReach: level) <= xp
                  && (level == 50 || QuestLevels.totalXP(toReach: level + 1) > xp), "level(forXP: \(xp)) is the highest reached")
        }
    }

    func testLevelProgress() {
        let progress = QuestLevels.progress(forXP: 7975 + 480)
        check(progress.level == 23 && progress.xpIntoLevel == 480 && progress.xpForLevel == 650,
              "480 / 650 XP at level 23")
        check(progress.xpToNext == 170, "170 XP to level 24")
        let top = QuestLevels.progress(forXP: 40_000)
        check(top.isMax && top.fraction == 1 && top.xpToNext == 0, "the cap is full and has nothing to go")
    }

    // MARK: - Badge tiers

    func testTierForLevel() {
        check(RankTier.forLevel(4) == nil, "no badge below 5")
        check(RankTier.forLevel(5) == .seed, "Seed at 5")
        check(RankTier.forLevel(10) == .sprout, "Sprout at 10")
        check(RankTier.forLevel(15) == .bud, "Bud at 15")
        check(RankTier.forLevel(29) == .bloom, "Bloom until 29")
        check(RankTier.forLevel(30) == .sapling, "Sapling at 30")
        check(RankTier.forLevel(40) == .heartwood, "Heartwood at 40")
        check(RankTier.forLevel(50) == .oldGrove, "Old Grove at 50")
        check(RankTier.next(after: 23) == .sapling, "after 23 comes Sapling")
        check(RankTier.next(after: 50) == nil, "nothing after Old Grove")
        check(RankTier.oldGrove.rawValue == "old-grove", "the server's spelling")
        check(RankTier.assetName(.oldGrove, full: true) == "QuestBadge/old-grove-full", "asset names")
        check(RankTier.assetName(nil, full: false) == "QuestBadge/no-badge-compact", "no badge has art too")
        check(UIImage(named: RankTier.assetName(.bloom, full: true)) != nil, "the exported assets ship")
    }

    func testTierRing() {
        check(QuestLevels.tierFraction(forXP: 0) == 0, "a newcomer's ring is empty")
        let from = QuestLevels.totalXP(toReach: 20), to = QuestLevels.totalXP(toReach: 30)
        check(abs(QuestLevels.tierFraction(forXP: (from + to) / 2) - 0.5) < 0.001, "halfway from Bloom to Sapling")
        check(QuestLevels.tierFraction(forXP: 34_300) == 1, "full at Old Grove")
    }

    func testSkinSlots() {
        check(QuestLevels.skinSlots.keys.sorted() == [12, 35, 45, 50],
              "skin slots at 12, 35, 45, 50")
    }

    // MARK: - Daily pick and resets

    /// Every slot names a skin the bundled catalogue draws, the levels each a
    /// different one, every slot only earned ones: 049's table.
    func testSkinSlotsMapToSkins() {
        let catalogue = Dictionary(uniqueKeysWithValues: MarkerSkinCatalog.bundled.skins.map { ($0.id, $0) })
        let levelSlots = QuestLevels.skinSlots.keys.map { "level-\($0)" }
        let questSlots = (QuestFactory.dailyPool + QuestFactory.weekly + QuestFactory.milestones).compactMap { $0.skinTier == nil ? nil : "quest-\($0.id)" }
        check(Set(QuestLevels.skinBySlot.keys) == Set(levelSlots + questSlots), "every reward slot is mapped")
        check(QuestLevels.skinBySlot.values.allSatisfy { catalogue[$0] != nil }, "every mapped skin is in the catalogue")
        check(Set(levelSlots.compactMap { QuestLevels.skinBySlot[$0] }).count == 4, "each level gives a different skin")
        check((levelSlots + questSlots).allSatisfy { catalogue[QuestLevels.skinBySlot[$0]!]?.availability == .earned },
              "every slot gives an earned skin")
        for (level, tier) in QuestLevels.skinSlots {
            let skin = QuestLevels.skinBySlot["level-\(level)"].flatMap { catalogue[$0] }
            check(skin?.rarity.rawValue == tier.rawValue, "level \(level)'s tier is its skin's rarity")
        }
    }

    /// A weekly skin quest promises its skin until the slot is granted, then XP only.
    func testRepeatSkinQuestStopsPromisingTheSkin() {
        let quest = QuestFactory.definition("walk-2000")!.quest(progress: 0, claimedAt: nil)
        var board = QuestBoard(quests: [quest], progress: QuestProgress(), grantsRewards: true, syncedAt: .now)
        check(board.offering(quest).skinTier == .rare, "first week promises the rare skin")
        board.progress.skins = [SkinReward(slot: "quest-walk-2000", tier: .rare)]
        check(board.offering(quest).skinTier == nil, "later weeks promise XP only")
    }

    func testDailyPick() {
        check(QuestFactory.dailySkipped(on: date("1970-01-01T12:00:00Z")) == "daily-collect", "day 0 skips the first")
        check(QuestFactory.dailySkipped(on: date("2026-10-13T00:00:00Z")) == "daily-like", "2026-10-13 skips like")
        check(QuestFactory.dailySkipped(on: date("2026-10-10T23:59:59Z")) == "daily-collect",
              "the whole UTC day is one pick")
        let today = QuestFactory.todaysDailies(date("2026-10-11T08:00:00Z"))
        check(today.count == 3 && today.allSatisfy { $0.xp == 20 }, "three a day, 20 XP each")
        check(QuestFactory.weekly.map(\.xp) == [60, 60, 80, 50, 40, 50], "the weekly XP and the sweep")
        check(QuestFactory.milestones.map(\.xp) == [50, 250, 400, 400, 300], "the milestone XP")
    }

    func testResetBoundaries() {
        let lateSunday = date("2026-10-11T23:59:59Z")
        check(QuestFactory.dayStart(lateSunday) == date("2026-10-11T00:00:00Z"), "the day starts at 00:00 UTC")
        check(QuestFactory.nextDailyReset(lateSunday) == date("2026-10-12T00:00:00Z"), "and resets at the next")
        check(QuestFactory.weekStart(lateSunday) == date("2026-10-05T00:00:00Z"),
              "Sunday still belongs to Monday's week")
        check(QuestFactory.nextWeeklyReset(lateSunday) == date("2026-10-12T00:00:00Z"),
              "the week resets Monday 00:00 UTC")
        check(QuestFactory.weekStart(date("2026-10-12T00:00:00Z")) == date("2026-10-12T00:00:00Z"),
              "Monday 00:00 starts a week")
    }

    // MARK: - Claims

    private let monday = (try? Date("2026-10-12T10:00:00Z", strategy: .iso8601)) ?? .now

    private func activity(plants: Int, at time: Date) -> QuestActivity {
        QuestActivity(planted: Array(repeating: .init(at: time, placeIDs: ["nbhd:toronto/annex"]), count: plants))
    }

    func testClaimStateMachine() throws {
        var ledger = QuestLedger()
        let none = QuestActivity()
        XCTAssertThrowsError(try ledger.claim("first-seed", activity: none, now: monday)) {
            check(($0 as? QuestLedger.ClaimError) == .notFinished, "an unfinished quest is refused")
        }
        XCTAssertThrowsError(try ledger.claim("nope", activity: none, now: monday)) {
            check(($0 as? QuestLedger.ClaimError) == .notOpen, "an unknown quest is refused")
        }
        let planted = activity(plants: 1, at: monday)
        check(ledger.quests(activity: planted, now: monday).first { $0.id == "first-seed" }?.state == .ready,
              "ready once done")
        let first = try ledger.claim("first-seed", activity: planted, now: monday)
        check(first.xpGained == 50 && first.xp == 50, "the claim grants 50 XP")
        let again = try ledger.claim("first-seed", activity: planted, now: monday)
        check(again.xpGained == 0 && again.xp == 50 && ledger.entries.count == 1, "a double claim grants nothing")
        check(ledger.quests(activity: planted, now: monday).first { $0.id == "first-seed" }?.state == .claimed,
              "then claimed")
    }

    func testDailyAndWeeklyResetForClaims() throws {
        var ledger = QuestLedger()
        let planted = activity(plants: 3, at: monday)
        _ = try ledger.claim("plant-3", activity: planted, now: monday)
        let nextMonday = monday.addingTimeInterval(7 * 86_400)
        let nextWeek = ledger.quests(activity: planted, now: nextMonday).first { $0.id == "plant-3" }
        check(nextWeek?.claimedAt == nil && nextWeek?.progress == 0,
              "last week's claim and plantings do not carry over")
        check(ledger.quests(activity: planted, now: nextMonday).first { $0.id == "plant-25" }?.progress == 3,
              "but milestones count every seed")
        check(ledger.weekStreak(now: nextMonday) == 1, "a streak survives into a week with no claim yet")
        check(ledger.weekStreak(now: nextMonday.addingTimeInterval(7 * 86_400)) == 0, "and ends a week later")
    }

    func testLevelUpGrantsSkinSlots() throws {
        var ledger = QuestLedger()
        ledger.entries = [.init(questID: "seed", period: .distantPast, xp: 200, claimedAt: monday)]
        let claim = try ledger.claim("plant-3", activity: activity(plants: 3, at: monday), now: monday)
        check(claim.previousLevel == 2 && claim.level == 3, "260 XP is level 3")
        check(claim.newSkins.isEmpty, "level 3 gives XP only, no skin")

        var later = QuestLedger()
        later.entries = [.init(questID: "seed", period: .distantPast, xp: QuestLevels.totalXP(toReach: 12) - 60, claimedAt: monday)]
        let twelve = try later.claim("plant-3", activity: activity(plants: 3, at: monday), now: monday)
        check(twelve.level == 12, "60 XP more is level 12")
        check(twelve.newSkins == [SkinReward(slot: "level-12", tier: .rare, skinID: "frosted-glass")],
              "level 12 grants Frosted Glass")
        check(claim.newTier == nil, "no badge until 5")
    }

    func testWeeklySweepAndWalk() {
        var ledger = QuestLedger()
        ledger.recordWalk(meters: 320, now: monday)
        ledger.recordWalk(meters: 100, now: monday)
        check(ledger.walkedByDay[QuestFactory.dayStart(monday)] == 320, "a day's walk only grows")
        ledger.recordWalk(meters: 900_000, now: monday)
        check(ledger.walkedByDay[QuestFactory.dayStart(monday)] == 60_000, "capped at 60 km")
        var activity = activity(plants: 3, at: monday)
        activity.walkedByDay = ledger.walkedByDay
        let sweep = ledger.quests(activity: activity, now: monday).first { $0.id == "weekly-all" }
        check(sweep?.progress == 2, "the sweep counts finished weeklies: Green Thumb and Wanderer")
    }

    func testCountsMatchWhatTheAppCounted() {
        let activity = QuestActivity(
            collected: [.init(at: monday, genre: "Jazz"), .init(at: monday, genre: "Jazz"),
                        .init(at: monday, genre: "Folk"), .init(at: monday.addingTimeInterval(-8 * 86_400), genre: "Pop")],
            planted: [.init(at: monday, placeIDs: ["nbhd:a", "city:x"]), .init(at: monday, placeIDs: ["nbhd:b"])],
            likes: [monday, monday])
        let week = QuestFactory.weekStart(monday)
        check(activity.count(.collected, since: week) == 3, "collections since Monday")
        check(activity.count(.genres, since: week) == 2, "distinct genres since Monday")
        check(activity.count(.neighbourhoods, since: .distantPast) == 2, "only nbhd: places count as neighbourhoods")
        check(activity.count(.likes, since: week) == 2, "likes given")
    }

    // MARK: - The sheet

    func testSectionsAndText() {
        let board = QuestBoard(quests: QuestLedger().quests(activity: QuestActivity(), now: monday),
                               progress: QuestProgress(), grantsRewards: true, syncedAt: monday)
        let newcomer = QuestSections(board: board)
        check(newcomer.todayTitle == "First steps" && newcomer.today.first?.id == "first-seed",
              "a newcomer starts with first steps")
        check(!newcomer.showsStats && newcomer.nextBadge == .seed, "no stats yet, Seed next")
        let walk = Quest(id: "walk-2000", cadence: .weekly, title: "Wanderer", detail: "km", symbolName: "figure.walk",
                         target: 2000, progress: 1400, xp: 80, skinTier: .rare)
        check(QuestText.subtitle(walk, newcomer: false, grantsRewards: true) == "1.4 of 2 km", "walks in km")
        var forager = Quest(id: "collect-5", cadence: .weekly, title: "Forager", detail: "seeds collected",
                            symbolName: "basket", target: 5, progress: 3, xp: 60)
        check(QuestText.subtitle(forager, newcomer: false, grantsRewards: true) == "3 of 5 seeds collected",
              "weekly units")
        forager.progress = 5
        check(QuestText.subtitle(forager, newcomer: false, grantsRewards: true) == "Done · 60 XP waiting", "ready")
        check(QuestText.subtitle(forager, newcomer: false, grantsRewards: false) == "Done",
              "no XP named without grants")
        forager.claimedAt = monday
        check(QuestText.reward(forager) == "60 XP", "claimed rewards drop the plus")
        check(QuestText.resetsIn(monday.addingTimeInterval(5 * 3600 + 120), now: monday) == "New in 5 h",
              "hours to reset")
        check(QuestToast.make(for: [walk, forager], grantsRewards: true)?.title == "2 quests complete",
              "toasts collapse")
        check(QuestCenter.localBoard(activity: QuestActivity(), now: monday).readyCount == 0,
              "an old server's board claims nothing")
        check(QuestText.xp(QuestProgress(xp: QuestLevels.totalXP(toReach: 23) + 480)) == "480 / 650 XP",
              "XP within the level")
        check(QuestText.xp(QuestProgress(xp: 40_000)) == "40000 XP", "the total at the top level")
    }
}

/// What 028 answers through PostgREST, captured from the throwaway stack.
@MainActor
final class QuestDecodingTests: XCTestCase {
    func testServerShapes() throws {
        let rows = Data("""
        [{"id":"daily-plant","cadence":"daily","title":"Plant a seed","detail":"Pin a song where you are","symbol":"leaf",
          "target":1,"progress":0,"xp":20,"skin_tier":null,"claimed_at":null},
         {"id":"walk-2000","cadence":"weekly","title":"Wanderer","detail":"km","symbol":"figure.walk",
          "target":2000,"progress":320,"xp":80,"skin_tier":"rare","claimed_at":"2026-10-10T22:32:33.495322+00:00"}]
        """.utf8)
        let progress = Data("""
        {"xp": 50, "level": 1, "skins": [], "badge_tier": null, "show_badge": true, "quests_done": 1, "week_streak": 1,
         "recent_claims": [{"id": "first-seed", "xp": 50, "title": "Plant your first seed", "symbol": "leaf",
                            "claimed_at": "2026-10-10T22:32:33.495322+00:00"}]}
        """.utf8)
        let board = try PostgRESTBackend.board(rows: rows, progress: progress)
        check(board.quests.count == 2 && board.quests[1].skinTier == .rare, "rows decode, skin tier included")
        check(board.quests[1].claimedAt != nil, "microsecond timestamps decode")
        check(board.progress.xp == 50 && board.progress.recentClaims.first?.questID == "first-seed", "progress decodes")
        check(board.grantsRewards, "a 028 server grants")
        let claim = try PostgRESTBackend.claim(Data("""
        {"xp": 50, "level": 1, "new_skins": [{"slot":"level-3","tier":"common","skin_id":null}],
         "xp_gained": 50, "badge_tier": null, "previous_level": 1}
        """.utf8))
        check(claim.xpGained == 50 && claim.newSkins.first?.tier == .common, "claims decode")
    }

    /// The X and Discord quests are retired (Settings links them instead). An
    /// older catalogue that still lists them, or a past claim, never shows.
    func testRetiredSocialQuestsAreDropped() throws {
        let rows = Data("""
        [{"id":"daily-plant","cadence":"daily","title":"Plant a seed","detail":"Pin a song where you are","symbol":"leaf",
          "target":1,"progress":0,"xp":20,"skin_tier":null,"claimed_at":null},
         {"id":"social-x","cadence":"milestone","title":"Visit Meadow on X","detail":"","symbol":"bubble.left",
          "target":1,"progress":0,"xp":10,"skin_tier":null,"claimed_at":null}]
        """.utf8)
        let progress = Data("""
        {"xp": 10, "level": 1, "skins": [], "badge_tier": null, "show_badge": true, "quests_done": 1, "week_streak": 1,
         "recent_claims": [{"id": "social-discord", "xp": 10, "title": "Visit the Meadow Discord", "symbol": "x",
                            "claimed_at": "2026-10-10T22:32:33.495322+00:00"}]}
        """.utf8)
        let board = try PostgRESTBackend.board(rows: rows, progress: progress)
        XCTAssertEqual(board.quests.map(\.id), ["daily-plant"])
        XCTAssertTrue(board.progress.recentClaims.isEmpty)
        XCTAssertTrue(QuestBoard.isRetired("social-x") && !QuestBoard.isRetired("walk-2000"))
        XCTAssertEqual(QuestMissionFamily(questID: "social-x"), .plant, "no social art left")
    }
}
