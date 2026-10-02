import SwiftUI

/// What the garden shows before there is anything in it.
///
/// One illustration, one plain line on how to fill it, and one quiet way to do
/// so. The action is deliberately compact: the tab bar's create button already
/// shouts, and an empty state should suggest, not demand.
struct EmptyGardenView: View {
    enum Mode { case planted, collected }

    var mode: Mode
    var action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            EmptyGardenSceneView(mode: mode == .planted ? .planted : .collected)
                .padding(.top, 8)

            VStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 24, weight: .bold))
                    .tracking(-0.3)
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .padding(.top, 8)

            Button(action: action) {
                Label(actionTitle, systemImage: actionSymbol)
                    .font(.subheadline)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
            .padding(.top, 20)
        }
        .padding(.bottom, 8)
    }

    private var title: String {
        mode == .planted ? "Nothing planted yet" : "Nothing collected yet"
    }

    private var message: String {
        switch mode {
        case .planted:
            return "Songs you plant show up here."
        case .collected:
            // A no-break space keeps the distance on one line.
            return "Find a seed on the map and walk within \(Int(GameRules.collectRadius))\u{00A0}m to collect it."
        }
    }

    private var actionTitle: String { mode == .planted ? "Plant a seed" : "Open map" }
    private var actionSymbol: String { mode == .planted ? "plus" : "map" }
}
