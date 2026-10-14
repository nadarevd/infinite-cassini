import SwiftUI

/// Settings › Invite friends: the share sheet with this account's invite link.
///
/// The code is asked for when the row appears (the server makes it on first
/// ask), and the row is a plain `ShareLink` once it has one. A server without
/// 037 hides the row rather than offering a share that cannot attribute.
struct InviteFriendsRow: View {
    @Environment(AppModel.self) private var model
    private enum Phase { case loading, ready(String), failed, unsupported }
    @State private var phase = Phase.loading

    var body: some View {
        Group {
            switch phase {
            case .ready(let code):
                ShareLink(item: SignupAttribution.inviteLink(for: code),
                          subject: Text("Meadow"),
                          message: Text("Come find songs on the map with me in Meadow. My invite code is \(code).")) {
                    HStack {
                        Label("Invite friends", systemImage: "person.badge.plus")
                        Spacer()
                        Text(verbatim: code)
                            .font(.subheadline.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("settings.invite")
            case .loading:
                HStack {
                    Label("Invite friends", systemImage: "person.badge.plus")
                    Spacer()
                    ProgressView()
                }
            case .failed:
                Button { Task { await load() } } label: {
                    HStack {
                        Label("Invite friends", systemImage: "person.badge.plus")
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
