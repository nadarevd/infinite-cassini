import Foundation
import Observation
import SwiftUI

/// Lightweight in-app toast queue, rendered as floating glass capsules.
@MainActor
@Observable
final class ToastCenter {

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var text: String
        var symbolName: String
        var tint: Color = .accentColor
        var action: Action?

        static func == (lhs: Toast, rhs: Toast) -> Bool { lhs.id == rhs.id }
    }

    /// One button under the text, for a toast that would otherwise be a
    /// dead end ("Open Settings").
    struct Action {
        var title: String
        var perform: @MainActor () -> Void
    }

    private(set) var toasts: [Toast] = []

    func show(_ text: String, symbol: String = "leaf.fill", tint: Color = .accentColor, action: Action? = nil) {
        let toast = Toast(text: text, symbolName: symbol, tint: tint, action: action)
        withAnimation(.bouncy) {
            toasts.append(toast)
            if toasts.count > 3 { toasts.removeFirst() }
        }
        Task {
            // Long enough to reach the button when there is one.
            try? await Task.sleep(for: .seconds(action == nil ? 3 : 6))
            withAnimation(.easeOut) {
                self.toasts.removeAll { $0.id == toast.id }
            }
        }
    }

    func error(_ text: String) {
        show(text, symbol: "exclamationmark.triangle.fill", tint: .orange)
    }
}
