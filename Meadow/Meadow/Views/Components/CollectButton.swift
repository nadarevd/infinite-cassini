import SwiftUI

/// The one Collect affordance, shared by the seed sheet and the player panel.
///
/// `SeedReach` made both screens ask the same question; this makes them give
/// the same answer. They each carried a copy of the same six-case switch, and
/// the copies had already drifted — different wording for the same verdict,
/// and only one of them stopped a second tap from firing a second request.
///
/// Screens hand over a verdict and an action. Everything about how a verdict
/// looks, whether it is offered as a button at all, and what happens while a
/// collect is in flight is settled here, once.
struct CollectButton: View {

    /// How much room the host gives this button.
    enum Prominence {
        /// Full width, in the seed sheet's action row.
        case wide
        /// Sized to its label, beside the player's other controls.
        case compact
    }

    let reach: SeedReach
    var prominence: Prominence = .wide
    /// Runs only when `reach` is `.collectable`. Re-entry is blocked until it
    /// returns, so a double-tap cannot post two collects.
    let collect: () async -> Void

    @State private var isCollecting = false

    var body: some View {
        if reach.isSettled {
            // Nothing the person does changes a settled verdict, so it is
            // stated rather than offered. A disabled button would read as
            // "keep trying" on a seed that expired last week.
            label
                .foregroundStyle(settledStyle)
                .padding(.vertical, prominence == .wide ? 8 : 0)
        } else {
            Button(action: startCollecting) { label }
                .buttonStyle(.glassProminent)
                .disabled(!reach.isCollectable || isCollecting)
                // The visible label moves between three strings as the fix
                // comes and goes, so Voice Control needs a stable phrase.
                .accessibilityInputLabels(["Collect"])
        }
    }

    private var label: some View {
        Label(reach.actionLabel, systemImage: reach.symbolName)
            .font(prominence == .wide ? .headline : .subheadline)
            .frame(maxWidth: prominence == .wide ? .infinity : nil)
    }

    private var settledStyle: AnyShapeStyle {
        reach == .alreadyCollected ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary)
    }

    private func startCollecting() {
        Task {
            isCollecting = true
            await collect()
            isCollecting = false
        }
    }
}

#Preview("Every verdict") {
    VStack(spacing: 16) {
        CollectButton(reach: .collectable) {}
        CollectButton(reach: .tooFar(140)) {}
        CollectButton(reach: .locationUnknown) {}
        CollectButton(reach: .expired) {}
        CollectButton(reach: .ownSeed) {}
        CollectButton(reach: .alreadyCollected) {}
        Divider()
        HStack {
            CollectButton(reach: .collectable, prominence: .compact) {}
            CollectButton(reach: .alreadyCollected, prominence: .compact) {}
        }
    }
    .padding()
}
