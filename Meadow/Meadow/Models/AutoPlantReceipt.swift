import Foundation

/// The in-app toast's words (the notification's live in `AutoPlantDayOverview`).
/// Pure, so the truncation rules are tested.
enum AutoPlantReceipt {

    /// Longest title shown whole inside the toast's quotes. Longer ones are
    /// cut so "here" and Undo always fit on one line.
    static let toastTitleLimit = 24

    /// Planted “<title>” here.
    static func toastText(title: String) -> String {
        "Planted “\(shortened(title))” here"
    }

    static let undoneText = "Removed. Auto-plant is still on."

    struct Notice: Equatable {
        var title: String
        var body: String
    }

    static func shortened(_ title: String) -> String {
        guard title.count > toastTitleLimit else { return title }
        let cut = title.prefix(toastTitleLimit - 1).trimmingCharacters(in: .whitespaces)
        return cut + "…"
    }
}

/// The one auto-plant notification a day: "You auto-planted 15 songs today!"
/// at 9:00 pm local time. Pure, with the clock and calendar passed in, so the
/// counting, the day boundary and the words are all tested.
///
/// Day boundary: a plant belongs to the next 9:00 pm after it. Plant at 3 pm
/// and it counts toward tonight's summary; plant at 9:30 pm (or 1 am) and it
/// counts toward the next evening's, which is the first 9:00 pm still to
/// come. So the "day" runs from 9:00 pm to 9:00 pm, and a summary never
/// needs to be sent for a moment that has already passed. A plant exactly at
/// 9:00:00 pm goes to the next day.
struct AutoPlantDayOverview: Codable, Equatable {
    static let hour = 21

    struct Entry: Codable, Equatable {
        var seedID: UUID?
        var title: String
    }

    /// When this summary is due: the 9:00 pm it counts toward.
    var fireDate: Date
    /// Oldest first, so the body names the first songs of the day.
    var entries: [Entry]

    var count: Int { entries.count }

    /// The next 9:00 pm strictly after `now`.
    static func fireDate(after now: Date, calendar: Calendar) -> Date {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: 0, second: 0),
                          matchingPolicy: .nextTime) ?? now.addingTimeInterval(24 * 3600)
    }

    /// The overview after a plant at `now`. Starts a fresh one when there is
    /// none, or when the stored one is for a 9:00 pm that has already passed
    /// (it was delivered, or missed, and either way it is spent). A stored one
    /// still to come is kept and restamped to the next 9:00 pm in the
    /// calendar's time zone, so travelling or a time zone change mid-day does
    /// not reset the count.
    static func recording(_ entry: Entry, to previous: AutoPlantDayOverview?, now: Date,
                          calendar: Calendar) -> AutoPlantDayOverview {
        let due = fireDate(after: now, calendar: calendar)
        var overview = previous.flatMap { $0.fireDate > now ? $0 : nil }
            ?? AutoPlantDayOverview(fireDate: due, entries: [])
        overview.fireDate = due
        overview.entries.append(entry)
        return overview
    }

    /// Without the plant that was undone. Unchanged when it is not in the
    /// overview (an earlier day's, or already spent).
    func removing(seedID: UUID) -> AutoPlantDayOverview {
        guard let index = entries.firstIndex(where: { $0.seedID == seedID }) else { return self }
        var copy = self
        copy.entries.remove(at: index)
        return copy
    }

    /// Stable per day, so scheduling again replaces the pending request
    /// rather than adding one, and replacing does not alert.
    func identifier(calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: fireDate)
        return String(format: "meadow.autoplant.day.%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    var notice: AutoPlantReceipt.Notice? {
        guard count > 0 else { return nil }
        let title = "You auto-planted \(count) \(count == 1 ? "song" : "songs") today!"
        let named = entries.prefix(2).map { "\u{201C}\(AutoPlantReceipt.shortened($0.title))\u{201D}" }
        let body: String
        switch count {
        case 1: body = "\(named[0]) is out in the meadow now."
        case 2: body = "\(named[0]) and \(named[1]) are out in the meadow now."
        default: body = "\(named[0]), \(named[1]) and \(count - 2) more are out in the meadow now."
        }
        return .init(title: title, body: body)
    }
}
