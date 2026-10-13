import Foundation
import Observation
import SwiftUI

/// Lightweight in-app toast queue, rendered as floating glass capsules.
///
/// Where they render: each tab puts a `ToastSlot` under its top controls, so
/// a toast takes room there and pushes the screen's own cards down instead
/// of laying glass over glass (bug 19). A screen without a slot still gets
/// them, from `ToastOverlay` at the root.
@MainActor
@Observable
final class ToastCenter {

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var text: String
        /// Nil for an error that is only text and an action, as the design
        /// draws "Meadow can't save to Photos".
        var symbolName: String?
        var tint: Color = .accentColor
        var action: Action?

        static func == (lhs: Toast, rhs: Toast) -> Bool { lhs.id == rhs.id }
    }

    /// One button after the text, for a toast that would otherwise be a dead
    /// end ("Open Settings") or that can be taken back ("Undo").
    struct Action {
        var title: String
        var perform: @MainActor () -> Void
    }

    /// The most shown at once; a fourth pushes the oldest out.
    static let maxShown = 3

    private(set) var toasts: [Toast] = []
    /// How many `ToastSlot`s are on screen. While any is, the root overlay
    /// stays empty so a toast is never drawn twice.
    private(set) var slotCount = 0

    func show(_ text: String, symbol: String? = "leaf.fill", tint: Color = .accentColor, action: Action? = nil,
              duration: Double? = nil) {
        var toast = Toast(text: text, symbolName: symbol, tint: tint)
        // An action is spent once used: the toast leaves first, so Undo can
        // never be offered twice for the same seed.
        toast.action = action.map { action in
            Action(title: action.title) { [weak self, id = toast.id] in
                self?.dismiss(id)
                action.perform()
            }
        }
        withAnimation(.bouncy) {
            toasts.append(toast)
            if toasts.count > Self.maxShown { toasts.removeFirst() }
        }
        // VoiceOver hears it wherever focus is; the action is a custom
        // action on the toast itself.
        AccessibilityNotification.Announcement(text).post()
        Task {
            // Long enough to reach the button when there is one.
            try? await Task.sleep(for: .seconds(duration ?? (action == nil ? 3 : 6)))
            dismiss(toast.id)
        }
    }

    func error(_ text: String) {
        show(text, symbol: "exclamationmark.triangle.fill", tint: .orange)
    }

    func dismiss(_ id: Toast.ID) {
        withAnimation(.easeOut) {
            toasts.removeAll { $0.id == id }
        }
    }

    func slotAppeared() { slotCount += 1 }
    func slotDisappeared() { slotCount = max(0, slotCount - 1) }
}
