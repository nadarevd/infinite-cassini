import XCTest
@testable import Meadow

/// A profile's plantings fold into one row per day from three up.
final class PlantedDayGroupingTests: XCTestCase {
    private let owner = UUID()
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func actor(_ id: UUID) -> ActivityActor {
        ActivityActor(id: id, displayName: "Riya", handle: "riya", avatarURL: nil)
    }

    private func seed(_ place: String? = nil) -> Seed {
        var seed = Seed(id: UUID(), planterID: owner, track: MockFixtures.fallbackTrack(for: MockFixtures.nearbyBlueprints[0]),
                        message: nil, latitude: 43.65, longitude: -79.39,
                        createdAt: .now, expiresAt: .now.addingTimeInterval(86_400),
                        pickUpCount: 2, likeCount: 0, placeName: place)
        seed.placeName = place
        return seed
    }

    private func planted(_ at: Date, by who: UUID? = nil, place: String? = "King-Spadina") -> Activity {
        var activity = Activity(id: UUID(), actor: actor(who ?? owner), createdAt: at,
                                payload: .planted(seed(place)), counts: .init())
        activity.placeName = place
        return activity
    }

    private func post(_ at: Date) -> Activity {
        Activity(id: UUID(), actor: actor(owner), createdAt: at,
                 payload: .text(body: "hi", media: [], seed: nil), counts: .init())
    }

    private func entries(_ items: [Activity]) -> [ProfileLaneEntry] {
        PlantedDayGrouping.entries(items, ownerID: owner, calendar: calendar)
    }

    private func groups(_ entries: [ProfileLaneEntry]) -> [PlantedDay] {
        entries.compactMap { if case .plantedDay(let day) = $0 { day } else { nil } }
    }

    func testTwoADayStayRowsAndThreeBecomeOne() {
        let two = [planted(date(19, 15)), planted(date(19, 14))]
        XCTAssertEqual(entries(two).count, 2)
        XCTAssertTrue(groups(entries(two)).isEmpty)

        let three = two + [planted(date(19, 13))]
        let result = entries(three)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(groups(result).first?.plantings.count, 3)
    }

    func testDaysSplitAtLocalMidnight() {
        let items = [planted(date(20, 0, 10)), planted(date(19, 23, 50)), planted(date(19, 23, 40)),
                     planted(date(19, 23, 30)), planted(date(20, 0, 5))]
        let result = entries(items)
        XCTAssertEqual(groups(result).count, 1, "the 19th has three, the 20th two")
        XCTAssertEqual(groups(result).first?.day, calendar.startOfDay(for: date(19, 12)))
        XCTAssertEqual(result.count, 3)
    }

    func testPostsKeepTheirOrderAndTheGroupSitsAtItsNewest() {
        let items = [post(date(19, 18)), planted(date(19, 17)), post(date(19, 16)),
                     planted(date(19, 15)), planted(date(19, 14)), post(date(18, 9))]
        let result = entries(items)
        XCTAssertEqual(result.count, 4)
        guard case .activity(let first) = result[0], case .plantedDay = result[1],
              case .activity(let third) = result[2], case .activity(let fourth) = result[3] else {
            return XCTFail("unexpected shape \(result)")
        }
        XCTAssertEqual(first.id, items[0].id)
        XCTAssertEqual(third.id, items[2].id)
        XCTAssertEqual(fourth.id, items[5].id)
    }

    func testOnlyTheOwnersOwnPlantingsGroup() {
        let other = UUID()
        var repost = planted(date(19, 12))
        repost.repostedBy = actor(other)
        var pinned = planted(date(19, 11))
        pinned.isPinned = true
        let items = [planted(date(19, 15), by: other), planted(date(19, 14), by: other),
                     planted(date(19, 13), by: other), repost, pinned, planted(date(19, 10))]
        XCTAssertTrue(groups(entries(items)).isEmpty)
        XCTAssertEqual(entries(items).count, items.count)
    }

    func testALaterPageGrowsTheSameRowWithoutDuplicates() {
        let first = [planted(date(19, 15)), planted(date(19, 14)), planted(date(19, 13))]
        let page1 = groups(entries(first))
        let second = [planted(date(19, 12)), planted(date(19, 11))]
        // A refresh can hand back a row already loaded; it must not count twice.
        let page2 = groups(entries(first + second + [first[2]]))
        XCTAssertEqual(page1.first?.id, page2.first?.id, "same day, same id: the list does not jump")
        XCTAssertEqual(page2.first?.plantings.count, 5)
        XCTAssertEqual(entries(first + second).count, 1)
    }

    func testAPageCanTipADayIntoAGroup() {
        let page1 = [post(date(19, 20)), planted(date(19, 15)), planted(date(19, 14))]
        XCTAssertTrue(groups(entries(page1)).isEmpty)
        XCTAssertEqual(groups(entries(page1 + [planted(date(19, 9))])).count, 1)
    }

    func testSummaryNamesAShareRoomOnly() {
        let same = groups(entries([planted(date(19, 3)), planted(date(19, 2)), planted(date(19, 1))]))[0]
        XCTAssertEqual(same.summary, "planted 3 seeds in King-Spadina")
        let mixed = groups(entries([planted(date(19, 3)), planted(date(19, 2), place: "Trinity Bellwoods"),
                                    planted(date(19, 1))]))[0]
        XCTAssertEqual(mixed.summary, "planted 3 seeds")
        let none = groups(entries([planted(date(19, 3), place: nil), planted(date(19, 2), place: nil),
                                   planted(date(19, 1), place: nil)]))[0]
        XCTAssertEqual(none.summary, "planted 3 seeds")
    }

    func testTotalsCountWhatTheRowsCarry() {
        let day = groups(entries([planted(date(19, 3)), planted(date(19, 2)), planted(date(19, 1))]))[0]
        XCTAssertEqual(day.totals, "6 collects")
    }
}
