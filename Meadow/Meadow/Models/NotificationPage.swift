import Foundation

/// A page of notifications, and where to continue from.
///
/// Cursor rather than offset, for the reason `ActivityPage` gives: an inbox
/// takes writes while it is being read, and an offset shifts under every one
/// of them.
struct NotificationPage: Sendable {
    var items: [MeadowNotification]
    /// Nil when the end has been reached.
    var nextCursor: String?
    /// How many rows are unread *in total*, not in this page.
    ///
    /// Carried on the page so the badge and the list can never disagree — a
    /// separate count fetched a moment later is a separate answer, and the one
    /// visible bug that produces is a badge showing 3 above an inbox with
    /// nothing new in it.
    var unreadCount: Int
}
