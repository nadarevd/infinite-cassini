import SwiftUI

/// A capsule search field for sheets: magnifying glass, the text, and a clear
/// button once there is something to clear.
///
/// 44pt tall so it is as easy to hit as the buttons around it. Focus is owned
/// by the caller, which decides when the keyboard should come up.
struct SearchField: View {
    var prompt: String
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding
    var onSubmit: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField(prompt, text: $text)
                .font(.body)
                .focused(isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                // Return means "show me": the keyboard goes so the results it
                // would cover can be seen.
                .onSubmit {
                    isFocused.wrappedValue = false
                    onSubmit()
                }

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(.tertiary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.trailing, -12)
                .accessibilityLabel("Clear search")
                .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(Color(.tertiarySystemFill), in: Capsule())
        .animation(Meadow.Motion.enter(0.18), value: text.isEmpty)
    }
}
