import Foundation

/// The words that tell you a seed was collected. Pure, so the rule for when
/// a run of pickups folds into one line is tested.
enum CollectReceipt {

    /// Collected “<title>” 🎶
    static func single(title: String) -> String {
        "Collected “\(title)” 🎶"
    }

    /// One auto-collect pass. A single pickup on a walk keeps its own line;
    /// several at once, or anything on an account's first pass (seeds that
    /// were already in reach when you signed in), fold into a count. Nil
    /// when nothing was collected.
    static func toastText(titles: [String], firstPass: Bool) -> String? {
        guard let first = titles.first else { return nil }
        if titles.count == 1 && !firstPass { return single(title: first) }
        return titles.count == 1 ? "Collected 1 seed nearby" : "Collected \(titles.count) seeds nearby"
    }
}
