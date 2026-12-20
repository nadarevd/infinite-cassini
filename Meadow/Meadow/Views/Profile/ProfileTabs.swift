import SwiftUI

/// The coordinate space a profile's scroll view names, so the tabs under it
/// can tell where they are on screen.
enum ProfileScroll {
    static let space = "ProfileScroll"

    /// The row of toolbar buttons (back, close, settings) the pinned tabs
    /// must sit beneath: the 44 pt glass buttons plus a little air.
    static let toolbarRow: CGFloat = 50

    /// Where the tabs pin, in the scroll view's own coordinates.
    @MainActor
    static func pinnedTop(scrollViewMinY: CGFloat) -> CGFloat {
        let statusBar = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.safeAreaInsets.top }
            .first ?? 0
        return max(0, statusBar - scrollViewMinY) + toolbarRow
    }

    /// How see-through the profile's own chrome (the tab strip) should be,
    /// 0 for today's opaque look and 1 to let the sheet's glass show.
    ///
    /// A sheet at a partial detent is Liquid Glass with the map behind it,
    /// and the strip's opaque fill read as a black band across it. At the
    /// large detent, and on a pushed page, the system draws the sheet opaque,
    /// and so does the strip. Keyed to where the sheet's top is rather than
    /// to the detent, which nothing below the presenter can read, and ramped
    /// so a drag between detents fades instead of popping. Pure, so
    /// `ProfileSheetLookTests` pins it.
    static func translucency(sheetTop: CGFloat, isInSheet: Bool) -> CGFloat {
        guard isInSheet else { return 0 }
        // The large detent sits under the status bar, below 140pt on every
        // phone; the medium one starts near the middle of the screen.
        let opaqueAt: CGFloat = 130, clearAt: CGFloat = 220
        return min(max((sheetTop - opaqueAt) / (clearAt - opaqueAt), 0), 1)
    }
}

extension EnvironmentValues {
    /// Set by a sheet that can show somebody's profile (the notifications
    /// panel, the player's planter link): leaves the sheet and opens that
    /// profile as a full page on the Feed. Nil on a full page already, which
    /// is what hides the button there.
    @Entry var openFullProfile: ((UUID) -> Void)? = nil
}

/// The bottom of a tab's list: asks for the next page once it comes within a
/// screen of the viewport, and shows a spinner while that page loads.
///
/// Measured against the profile's scroll view, not `onAppear`. The pages sit
/// inside a horizontal pager laid out at full height, so every row "appears"
/// at once and `onAppear` would page through a whole history on open.
struct ProfilePageEnd: View {
    var isActive: Bool
    var isLoading: Bool
    var loadMore: () async -> Void

    @State private var isNear = false

    var body: some View {
        ProgressView()
            .opacity(isLoading ? 1 : 0)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .named(ProfileScroll.space)) else { return false }
                let y = proxy.frame(in: .named(ProfileScroll.space)).minY
                return y < viewport.height * 2
            } action: { isNear = $0 }
            // Keyed on both, so switching to a tab already scrolled to its end
            // pages it without another scroll. The loop covers a page that
            // loads and still leaves the end in reach; capped, so a failing
            // request cannot spin. `isLoading` is not in the key: changing it
            // would cancel the very load that changed it.
            .task(id: Trigger(isNear: isNear, isActive: isActive)) {
                var attempts = 0
                while isNear, isActive, attempts < 5, !Task.isCancelled {
                    await loadMore()
                    attempts += 1
                    try? await Task.sleep(for: .milliseconds(150))
                }
            }
    }

    private struct Trigger: Hashable {
        var isNear: Bool
        var isActive: Bool
    }
}

/// A tab under a profile: one of the activity lanes, or the person's seeds.
enum ProfileTab: Hashable, Identifiable {
    case lane(ActivityLane)
    case seeds

    var id: String {
        switch self {
        case .lane(let lane): return lane.title
        case .seeds: return "Seeds"
        }
    }

    var title: String { id }

    var symbol: String {
        switch self {
        case .lane(let lane): return lane.symbol
        case .seeds: return "leaf"
        }
    }

    var empty: String {
        switch self {
        case .lane(let lane): return lane.empty
        case .seeds: return "No seeds yet."
        }
    }
}


extension ActivityLane {
    var title: String {
        switch self {
        case .posts:   return "Posts"
        case .replies: return "Replies"
        case .reposts: return "Reposts"
        case .likes:   return "Likes"
        }
    }

    var symbol: String {
        switch self {
        case .posts:   return "text.alignleft"
        case .replies: return "bubble.right"
        case .reposts: return "arrow.2.squarepath"
        case .likes:   return "heart"
        }
    }

    var empty: String {
        switch self {
        case .posts:   return "Nothing posted yet."
        case .replies: return "Nothing replied to yet."
        case .reposts: return "Nothing passed on yet."
        case .likes:   return "Nothing liked yet."
        }
    }
}

/// A lane whose first page failed: says so, with a way to ask again.
struct LaneRetry: View {
    var retry: () async -> Void

    var body: some View {
        Button {
            Task { await retry() }
        } label: {
            Label("Couldn't load this. Tap to retry.", systemImage: "arrow.clockwise")
                .font(.footnote)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .padding(.vertical, 40)
    }
}
