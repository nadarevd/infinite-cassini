import SwiftUI

// MARK: - Toasts

/// The live toasts, newest last, as the design's glass capsules
/// (`Meadow/Components` → Toast).
struct ToastStack: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: Meadow.Space.s) {
            ForEach(model.toasts.toasts) { toast in
                ToastView(toast: toast)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.bouncy, value: model.toasts.toasts)
    }
}

/// One toast. One line when it fits, with the action trailing; wrapped at
/// large text sizes, with the action under the text and the corners kept.
struct ToastView: View {
    let toast: ToastCenter.Toast

    static let cornerRadius: CGFloat = 22

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Meadow.Space.s) {
                icon
                message.fixedSize()
                actionButton
            }
            HStack(alignment: .firstTextBaseline, spacing: Meadow.Space.s) {
                icon
                VStack(alignment: .leading, spacing: 6) {
                    message.fixedSize(horizontal: false, vertical: true)
                    actionButton
                }
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, Meadow.Space.l)
        .padding(.vertical, 11)
        .glassEffect(.regular, in: .rect(cornerRadius: Self.cornerRadius))
        // One element for VoiceOver, with the action as its custom action
        // rather than a second stop the person has to find.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(toast.text)
        .accessibilityActions {
            if let action = toast.action {
                Button(action.title) { action.perform() }
            }
        }
    }

    @ViewBuilder private var icon: some View {
        if let symbol = toast.symbolName {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundStyle(toast.tint)
        }
    }

    private var message: some View {
        Text(toast.text)
            .font(.footnote.weight(.medium))
            .foregroundStyle(Meadow.ink)
    }

    @ViewBuilder private var actionButton: some View {
        if let action = toast.action {
            Button(action.title) { action.perform() }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Meadow.statusSuccess)
                .buttonStyle(.plain)
                .fixedSize()
        }
    }
}

/// Where a screen's toasts go: under its top controls, floating over the
/// content. The slot itself is zero height, so a toast never moves the
/// screen.
struct ToastSlot: View {
    @Environment(AppModel.self) private var model
    /// Space above and below the toasts, only while there are any, so an
    /// empty slot changes nothing about the screen.
    var top: CGFloat = 0
    var bottom: CGFloat = 0

    var body: some View {
        Color.clear
            .frame(height: 0)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .top) {
                ToastStack().padding(.top, top).fixedSize(horizontal: false, vertical: true)
            }
            .zIndex(1)
            .onAppear { model.toasts.slotAppeared() }
            .onDisappear { model.toasts.slotDisappeared() }
    }
}

extension View {
    /// A toast slot along the top edge, for a screen whose top controls are
    /// the navigation bar: content scrolls in below the toasts.
    func toastSlotUnderBar() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            ToastSlot(top: 4, bottom: Meadow.Space.s).padding(.horizontal, Meadow.Space.l)
        }
    }
}

/// The fallback for a screen with no slot of its own, at the top of the app.
struct ToastOverlay: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.toasts.slotCount == 0 {
            ToastStack().padding(.top, Meadow.Space.s).padding(.horizontal, Meadow.Space.l)
        }
    }
}
