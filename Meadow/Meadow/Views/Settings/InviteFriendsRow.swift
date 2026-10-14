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
    /// Opens the invite sheet with this code; the screen presents it.
    var open: (String) -> Void

    private var label: some View { Label("Invite friends", systemImage: "person.badge.plus") }

    var body: some View {
        Group {
            switch phase {
            case .ready(let code):
                Button { open(code) } label: {
                    HStack {
                        label
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .foregroundStyle(Meadow.ink)
                .accessibilityIdentifier("settings.invite")
            case .loading:
                HStack {
                    label
                    Spacer()
                    ProgressView()
                }
            case .failed:
                Button { Task { await load() } } label: {
                    HStack {
                        label
                        Spacer()
                        Text("Try again").foregroundStyle(Meadow.link)
                    }
                }
            case .unsupported:
                EmptyView()
            }
        }
        .task { await load() }
    }

    private func load() async {
        phase = .loading
        do {
            phase = .ready(try await model.referralCode())
        } catch MeadowBackendError.unsupported {
            phase = .unsupported
        } catch {
            phase = .failed
        }
    }
}
