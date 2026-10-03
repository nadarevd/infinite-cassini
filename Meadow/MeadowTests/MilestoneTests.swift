import XCTest
@testable import Meadow

/// The like and comment milestone ladder.
///
/// The ladder lives twice, in `Milestone.thresholds` and in the array literal
/// in `docs/sql/004_milestones.sql`, and it is the server's copy that decides
/// what reaches a real inbox. One test reads that file and compares, so the
/// two cannot drift without this failing.
final class MilestoneTests: XCTestCase {

    func testLadderAndItsSQLTwin() throws {
        check(Milestone.thresholds == [1, 2, 3, 5, 10, 20, 50, 100, 250],
              "the ladder is 1, 2, 3, 5, 10, 20, 50, 100, 250")
        check(Milestone.thresholds == Milestone.thresholds.sorted(),
              "the ladder is ascending")
        let sql = try sqlThresholds()
        check(sql == Milestone.thresholds,
              "docs/sql/004_milestones.sql carries the same ladder")
    }

    func testShouldNotifyEveryCountFrom0To300() {
        let ladder = Set(Milestone.thresholds)
        for count in 0...300 {
            check(Milestone.shouldNotify(count: count) == ladder.contains(count),
                  "shouldNotify(\(count))")
        }
        check(!Milestone.shouldNotify(count: -1), "a negative count stays quiet")
        check((1...25).filter(Milestone.shouldNotify) == [1, 2, 3, 5, 10, 20],
              "likes 1 to 25 notify only at 1, 2, 3, 5, 10 and 20")
    }

    func testCopy() {
        check(Milestone.title(for: .like, count: 20) == "Your seed is picking up traction 🌱 (20 likes)",
              "20 likes is traction")
        check(Milestone.title(for: .like, count: 50) == "Your seed hit 50 likes", "50 likes")
        check(Milestone.title(for: .like, count: 100) == "Your seed hit 100 likes", "100 likes")
        check(Milestone.title(for: .like, count: 250) == "Your seed hit 250 likes", "250 likes")
        check(Milestone.title(for: .comment, count: 50) == "Your seed hit 50 comments", "50 comments")
        check(Milestone.title(for: .comment, count: 20)?.contains("(20 comments)") == true, "20 comments")
        check(Milestone.title(for: .like, count: 5) == "Your seed has 5 likes", "5 likes")
        check(Milestone.title(for: .like, count: 7) == nil, "no copy off the ladder")
        check(Milestone.title(for: .comment, count: 251) == nil, "no copy past the ladder")
        for count in Milestone.thresholds {
            check(Milestone.title(for: .like, count: count) != nil, "like copy at \(count)")
            check(Milestone.title(for: .comment, count: count) != nil, "comment copy at \(count)")
        }
    }

    /// The `array[...]` literal on the line tagged `milestone-ladder` in the
    /// SQL, found relative to this source file. The simulator can read the
    /// host's file system, so this works under `xcodebuild test`.
    private func sqlThresholds() throws -> [Int] {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("docs/sql/004_milestones.sql")
        let sql = try String(contentsOf: url, encoding: .utf8)
        let line = try XCTUnwrap(
            sql.split(separator: "\n").first { $0.contains("-- milestone-ladder") && $0.contains("array[") },
            "no milestone-ladder line in \(url.path)")
        let open = try XCTUnwrap(line.range(of: "array["))
        let close = try XCTUnwrap(line.range(of: "]", range: open.upperBound..<line.endIndex))
        return line[open.upperBound..<close.lowerBound]
            .split(separator: ",")
            .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
    }
}
