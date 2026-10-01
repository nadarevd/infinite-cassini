import SwiftUI

/// A centred message with a symbol in a soft circle, and an optional action.
///
/// The newer empty-state treatment from the design file. `EmptyStateView`
/// remains for the screens that have not moved over yet.
struct IconMessageView: View {
    var symbol: String
    var title: String
    var message: String
    var action: Action?

    struct Action {
        var title: String
        var perform: () -> Void
    }

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 64, height: 64)
                .background(Color(.tertiarySystemFill), in: Circle())
                .padding(.bottom, 8)
                .accessibilityHidden(true)

            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let action {
                Button(action.title, action: action.perform)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .padding(.top, 10)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 40)
    }
}
