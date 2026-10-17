import SwiftUI

/// Settings › Invite friends: opens `InviteSheet` with this account's code.
///
/// The code is asked for when the row appears (the server makes it on first
/// ask). The row shows no code: it belongs on the card (Figma 511:410 states:
/// ready, loading, failed, and hidden on a server without 037, rather than
/// offering a share that cannot attribute).
struct InviteFriendsRow: View {
    @Environment(AppModel.self) private var model
    private enum Phase { case loading, ready(String), failed, unsupported }
    @State private var phase = Phase.loading
    /// Tapped before the code arrived: open as soon as it does.
    @State private var opensWhenReady = false
    /// Opens the invite sheet with this code; the screen presents it.
    var open: (String) -> Void

    var body: some View {
        // One row whatever the phase. A `Group` in a `Form` hands its
        // modifiers to each branch, so every phase was a new row with its own
        // `.task`: each load replaced the row, cancelling itself and starting
        // again, and the button never stayed on screen long enough to tap.
        if case .unsupported = phase {
            EmptyView()
        } else {
            Button(action: tap) {
                HStack {
                    Label("Invite friends", systemImage: "person.badge.plus")
                    Spacer()
                    trailing
                }
                .contentShape(.rect)
            }
            .foregroundStyle(Meadow.ink)
            .accessibilityIdentifier("settings.invite")
            .task { await load() }
        }
    }

    @ViewBuilder private var trailing: some View {
        switch phase {
        case .ready:
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        case .loading:
            ProgressView()
        case .failed:
            Text("Try again").foregroundStyle(Meadow.link)
        case .unsupported:
            EmptyView()
        }
    }

    private func tap() {
        switch phase {
        case .ready(let code):
            open(code)
        case .failed:
            opensWhenReady = true
            Task { await load() }
        case .loading:
            opensWhenReady = true
        case .unsupported:
            break
        }
    }

    private func load() async {
        // The row reappears as the form scrolls; a code it has is still good.
        if case .ready = phase { return }
        phase = .loading
        do {
            let code = try await model.referralCode()
            phase = .ready(code)
            if opensWhenReady { opensWhenReady = false; open(code) }
        } catch MeadowBackendError.unsupported {
            phase = .unsupported
        } catch {
            phase = .failed
        }
    }
}
