import XCTest
@testable import Meadow

/// Quest metric to mission art (Figma `Quest/Mission Art`).
final class QuestMissionFamilyTests: XCTestCase {

    func testEveryMetricHasItsFamily() {
        let expected: [String: QuestMissionFamily] = [
            "walk_m": .walk, "plants": .plant, "collected": .collect, "likes": .like,
            "genres": .listen, "neighbourhoods": .explore, "weekly_done": .cleanSweep
        ]
        for (metric, family) in expected {
            XCTAssertEqual(QuestMissionFamily(metricName: metric), family, metric)
        }
        XCTAssertEqual(QuestMissionFamily.byMetric.count, expected.count)
    }

    func testUnknownMetricFallsBackToTheSprout() {
        XCTAssertEqual(QuestMissionFamily(metricName: "steps_climbed"), .plant)
        XCTAssertEqual(QuestMissionFamily(metric: nil), QuestMissionFamily.fallback)
    }

    func testQuestIDFindsItsMetric() {
        XCTAssertEqual(QuestMissionFamily(questID: "walk-2000"), .walk)
        XCTAssertEqual(QuestMissionFamily(questID: "genres-3"), .listen)
        XCTAssertEqual(QuestMissionFamily(questID: "weekly-all"), .cleanSweep)
        XCTAssertEqual(QuestMissionFamily(questID: "nbhd-10"), .explore)
        XCTAssertEqual(QuestMissionFamily(questID: "a-quest-from-a-newer-server"), .fallback)
    }

    func testEveryFamilyHasBothAssets() {
        for family in QuestMissionFamily.allCases {
            for detail in [false, true] {
                XCTAssertNotNil(UIImage(named: family.assetName(detail: detail)), family.assetName(detail: detail))
            }
        }
    }
}
