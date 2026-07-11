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
    }

    private(set) var toasts: [Toast] = []

    func show(_ text: String, symbol: String = "leaf.fill", tint: Color = .accentColor) {
        let toast = Toast(text: text, symbolName: symbol, tint: tint)
        withAnimation(.bouncy) {
            toasts.append(toast)
            if toasts.count > 3 { toasts.removeFirst() }
        }
        Task {
            try? await Task.sleep(for: .seconds(3))
            withAnimation(.easeOut) {
                self.toasts.removeAll { $0.id == toast.id }
            }
        }
    }

    func error(_ text: String) {
        show(text, symbol: "exclamationmark.triangle.fill", tint: .orange)
    }
}
