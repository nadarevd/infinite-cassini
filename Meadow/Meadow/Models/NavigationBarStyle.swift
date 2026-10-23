import Foundation

/// How the tab bar presents the plant button.
///
/// `separate` is the iOS 26 detached circle beside the bar; `inBar` puts the
/// button in the middle of one continuous bar, between Garden and Feed.
enum NavigationBarStyle: String, Codable, CaseIterable, Identifiable {
    case separate
    case inBar

    var id: String { rawValue }

    var title: String {
        switch self {
        case .separate: return "Separate plant button"
        case .inBar:    return "Plant button in the bar"
        }
    }

    /// The value beside Settings › Appearance.
    var shortTitle: String {
        switch self {
        case .separate: return "Separate"
        case .inBar:    return "In the bar"
        }
    }

    /// The order the bar shows its items in, which is also VoiceOver's order.
    var tabOrder: [AppTab] {
        switch self {
        case .separate: return [.explore, .garden, .feed, .profile, .plant]
        case .inBar:    return [.explore, .garden, .plantInBar, .feed, .profile]
        }
    }
}
