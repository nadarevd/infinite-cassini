import Foundation

/// The words that tell you an auto-plant happened: the in-app toast and the
/// notification. Pure, so the truncation and grouping rules are tested.
enum AutoPlantReceipt {

    /// Longest title shown whole inside the toast's quotes. Longer ones are
    /// cut so "here" and Undo always fit on one line.
    static let toastTitleLimit = 24
    /// From this many plants on one walk, the notifications fold into one.
    static let groupFrom = 3

    /// Planted “<title>” here.
    static func toastText(title: String) -> String {
        "Planted “\(shortened(title))” here"
    }

    static let undoneText = "Removed. Auto-plant is still on."

    struct Notice: Equatable {
        var title: String
        var body: String
    }

    /// One plant: the song, then who and where.
    static func notice(title: String, artist: String, place: String?) -> Notice {
        Notice(title: "Planted “\(title)”", body: place.map { "\(artist), at \($0)" } ?? artist)
    }

    /// Several plants on one walk, newest first. Nil below `groupFrom`, where
    /// each plant keeps its own notification and its own Undo.
    static func groupedNotice(titles: [String]) -> Notice? {
        guard titles.count >= groupFrom else { return nil }
        let named = titles.prefix(2).map { "“\($0)”" }.joined(separator: ", ")
        return Notice(title: "Planted \(titles.count) songs on your walk",
                      body: "\(named) and \(titles.count - 2) more")
    }

    static func undoneNotice(title: String) -> Notice {
        Notice(title: "Removed “\(title)”", body: "Auto-plant is still on.")
    }

    private static func shortened(_ title: String) -> String {
        guard title.count > toastTitleLimit else { return title }
        let cut = title.prefix(toastTitleLimit - 1).trimmingCharacters(in: .whitespaces)
        return cut + "…"
    }
}
