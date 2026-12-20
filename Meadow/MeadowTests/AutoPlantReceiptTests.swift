import XCTest
@testable import Meadow

/// What an auto-plant says. Every plant is announced, so these words are
/// the feature as much as the planting is.
final class AutoPlantReceiptTests: XCTestCase {

    func testToastKeepsHereVisible() {
        check(AutoPlantReceipt.toastText(title: "Dreams") == "Planted “Dreams” here", "a short title is whole")
        let exact = String(repeating: "a", count: 24)
        check(AutoPlantReceipt.toastText(title: exact) == "Planted “\(exact)” here", "24 characters still fit")
        check(AutoPlantReceipt.toastText(title: "Instant Crush (feat. Julian Casablancas)")
              == "Planted “Instant Crush (feat. Ju…” here", "a long title is cut inside the quotes")
        check(AutoPlantReceipt.toastText(title: "Twenty two characters  and more")
              == "Planted “Twenty two characters…” here", "no space is left before the ellipsis")
    }

    // MARK: Day overview

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Toronto")!
        return c
    }

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func entry(_ title: String, _ id: UUID? = UUID()) -> AutoPlantDayOverview.Entry {
        .init(seedID: id, title: title)
    }

    func testPlantBeforeNinePmCountsTowardTonight() {
        let o = AutoPlantDayOverview.recording(entry("A"), to: nil, now: at(18, 15), calendar: calendar)
        check(o.fireDate == at(18, 21), "9 pm the same day")
    }

    func testPlantAfterNinePmCountsTowardTomorrow() {
        check(AutoPlantDayOverview.recording(entry("A"), to: nil, now: at(18, 21, 30), calendar: calendar).fireDate
              == at(19, 21), "9:30 pm rolls to the next evening")
        check(AutoPlantDayOverview.recording(entry("A"), to: nil, now: at(19, 1), calendar: calendar).fireDate
              == at(19, 21), "1 am belongs to that evening")
        check(AutoPlantDayOverview.recording(entry("A"), to: nil, now: at(18, 21), calendar: calendar).fireDate
              == at(19, 21), "exactly 9 pm is already tomorrow's")
    }

    func testPlantsAccumulateAndStaleOverviewStartsOver() {
        var o = AutoPlantDayOverview.recording(entry("A"), to: nil, now: at(18, 17), calendar: calendar)
        o = AutoPlantDayOverview.recording(entry("B"), to: o, now: at(18, 20), calendar: calendar)
        check(o.count == 2, "same evening adds up")
        let next = AutoPlantDayOverview.recording(entry("C"), to: o, now: at(19, 10), calendar: calendar)
        check(next.count == 1 && next.fireDate == at(19, 21), "a spent overview is not carried over")
    }

    func testTimeZoneChangeMidDayKeepsTheCount() {
        var vancouver = Calendar(identifier: .gregorian)
        vancouver.timeZone = TimeZone(identifier: "America/Vancouver")!
        var o = AutoPlantDayOverview.recording(entry("A"), to: nil, now: at(18, 17), calendar: calendar)
        o = AutoPlantDayOverview.recording(entry("B"), to: o, now: at(18, 18), calendar: vancouver)
        check(o.count == 2, "the count survives the zone change")
        check(o.fireDate == AutoPlantDayOverview.fireDate(after: at(18, 18), calendar: vancouver), "restamped to 9 pm there")
    }

    func testLongTitlesAreShortenedInTheBody() {
        let long = String(repeating: "x", count: 60)
        let body = AutoPlantDayOverview(fireDate: at(18, 21), entries: [entry(long), entry("B"), entry("C")]).notice?.body
        check(body?.contains(long) == false && body?.hasSuffix("and 1 more are out in the meadow now.") == true, "shortened")
    }

    func testUndoLowersTheCountToZero() {
        let a = UUID(), b = UUID()
        var o = AutoPlantDayOverview.recording(entry("A", a), to: nil, now: at(18, 17), calendar: calendar)
        o = AutoPlantDayOverview.recording(entry("B", b), to: o, now: at(18, 18), calendar: calendar)
        o = o.removing(seedID: a)
        check(o.count == 1 && o.entries[0].title == "B", "the undone one is gone")
        check(o.removing(seedID: UUID()) == o, "an unknown seed changes nothing")
        check(o.removing(seedID: b).count == 0 && o.removing(seedID: b).notice == nil, "zero has no notification")
    }

    func testIdentifierIsStablePerDay() {
        let one = AutoPlantDayOverview(fireDate: at(18, 21), entries: [entry("A")])
        let two = AutoPlantDayOverview(fireDate: at(18, 21), entries: [entry("A"), entry("B")])
        check(one.identifier(calendar: calendar) == two.identifier(calendar: calendar), "same id replaces")
        check(one.identifier(calendar: calendar) == "meadow.autoplant.day.2026-12-18", "dated")
    }

    func testOverviewWords() {
        func overview(_ titles: [String]) -> AutoPlantReceipt.Notice? {
            AutoPlantDayOverview(fireDate: at(18, 21), entries: titles.map { entry($0) }).notice
        }
        check(overview(["Dreams"]) == .init(title: "You auto-planted 1 song today!",
                                            body: "“Dreams” is out in the meadow now."), "singular")
        check(overview(["A", "B"])?.title == "You auto-planted 2 songs today!", "plural")
        check(overview(["A", "B"])?.body == "“A” and “B” are out in the meadow now.", "two named")
        let fifteen = (1...15).map { "S\($0)" }
        check(overview(fifteen)?.title == "You auto-planted 15 songs today!", "count")
        check(overview(fifteen)?.body == "“S1”, “S2” and 13 more are out in the meadow now.", "rest counted")
        check(overview([]) == nil, "nothing, no notice")
    }
}

/// Which songs the Garden's playlist export still has to add.
final class PlaylistExportMissingTests: XCTestCase {
    typealias Key = AppleMusicPlaylistExporter.SongKey

    func testOnlyNewSongsAreAdded() {
        let songs = [Key(id: "1", isrc: "A"), Key(id: "2", isrc: "B"), Key(id: "3", isrc: nil)]
        let fresh = AppleMusicPlaylistExporter.missing(songs, presentIDs: ["1"], presentISRCs: ["B"])
        check(fresh.map(\.id) == ["3"], "present by id or by ISRC is skipped")
    }

    func testNothingNewAndRepeats() {
        let songs = [Key(id: "1", isrc: nil)]
        check(AppleMusicPlaylistExporter.missing(songs, presentIDs: ["1"], presentISRCs: []).isEmpty, "up to date")
        let twice = [Key(id: "9", isrc: "Z"), Key(id: "9", isrc: "Z"), Key(id: "8", isrc: "Z")]
        check(AppleMusicPlaylistExporter.missing(twice, presentIDs: [], presentISRCs: []).map(\.id) == ["9"],
              "a song collected twice, or the same recording, is one entry")
    }
}
