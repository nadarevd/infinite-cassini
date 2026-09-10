import SwiftUI

extension View {

    /// Runs `action` once `value` has stopped changing for `delay`.
    ///
    /// The plain `onChange(of:)` fires on every intermediate value, which is
    /// right for anything cheap and wrong for anything the eye follows — a map
    /// camera chasing each letter of a search term, say. Every change restarts
    /// the clock, so a burst of them costs one `action` at the end instead of
    /// one apiece.
    ///
    /// `delay` is read at the moment the value changes, so it can vary: pass
    /// `.zero` for the changes that should land immediately and a real
    /// interval only for the ones that arrive in bursts. Deliberately built on
    /// `onChange` rather than `task(id:)` — `task` restarts whenever the view
    /// reappears, which would fire `action` on returning to a screen where
    /// nothing had actually changed.
    func onChange<V: Equatable>(of value: V,
                                debouncedBy delay: Duration,
                                perform action: @escaping () -> Void) -> some View {
        modifier(DebouncedChangeModifier(value: value, delay: delay, action: action))
    }
}

private struct DebouncedChangeModifier<V: Equatable>: ViewModifier {
    let value: V
    let delay: Duration
    let action: () -> Void

    /// The change that is waiting to be acted on, kept so the next one can
    /// call it off. `@State` as a holder, not as tracked data — nothing about
    /// the view's appearance depends on it.
    @State private var pending: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onChange(of: value) {
                pending?.cancel()
                pending = Task {
                    try? await Task.sleep(for: delay)
                    // `try?` swallows the cancellation that `cancel()` raises,
                    // so the sleep returning is not on its own permission to
                    // act — a superseded change must stay superseded.
                    guard !Task.isCancelled else { return }
                    action()
                }
            }
            .onDisappear {
                pending?.cancel()
                pending = nil
            }
    }
}
