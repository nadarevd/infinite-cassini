import AuthenticationServices
import SwiftUI

/// Account management: who you're signed in as, sign out, and deletion.
struct AccountSettingsView: View {
    @Environment(AppModel.self) private var model

    @State private var showSignOut = false
    @State private var showDeleteFirst = false
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var failure: String?
    /// Kept alive for the Apple confirmation; the controller holds it weakly.
    @State private var appleRequest = AppleIDRequest()

    var body: some View {
        List {
            if let me = model.me {
                Section("Signed in as") {
                    HStack(spacing: 12) {
                        AvatarView(profile: me, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(me.displayName).font(.subheadline.weight(.semibold))
                            Text(me.handleFormatted)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                Button {
                    showSignOut = true
                } label: {
                    Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } footer: {
                Text("Your seeds stay planted and your garden is waiting when you sign back in.")
            }

            Section {
                Button(role: .destructive) {
                    showDeleteFirst = true
                } label: {
                    if isDeleting {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Deleting…")
                        }
                    } else {
                        Label("Delete account", systemImage: "trash")
                    }
                }
                .disabled(isDeleting)
            } header: {
                Text("Danger zone")
            } footer: {
                Text("Permanently removes your account, every seed you've planted, everything you've collected, and your likes, comments and follows. This can't be undone.")
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Sign out of Meadow?",
                            isPresented: $showSignOut, titleVisibility: .visible) {
            Button("Sign out", role: .destructive) { Task { await model.signOut() } }
            Button("Cancel", role: .cancel) {}
        }
        // Two steps, because this is irreversible and the button sits one tap
        // away from ordinary settings.
        .confirmationDialog("Delete your account?",
                            isPresented: $showDeleteFirst, titleVisibility: .visible) {
            Button("Continue", role: .destructive) { showDeleteConfirm = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Everything you've planted and collected will be permanently removed.")
        }
        .alert("This can't be undone", isPresented: $showDeleteConfirm) {
            Button("Delete forever", role: .destructive) { Task { await delete() } }
            Button("Keep my account", role: .cancel) {}
        } message: {
            // Apple requires that an app tell people account deletion does not
            // stop billing, and where it actually stops.
            Text(BetaMode.sellsSubscription
                 ? "Are you sure you want to permanently delete your Meadow account? This does not cancel a Meadow+ subscription — cancel that in Settings › Apple Account › Subscriptions."
                 : "Are you sure you want to permanently delete your Meadow account? Your seeds, your garden and your posts are removed and cannot be brought back.")
        }
        .alert("Couldn't delete the account", isPresented: .init(
            get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    private func delete() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await model.deleteAccount()
        } catch AuthError.needsAppleAuthorization {
            // Signed in with Apple: Apple has to confirm, so the server can
            // revoke Meadow's access along with the account.
            do {
                let code = try await appleAuthorizationCode()
                try await model.deleteAccount(appleAuthorizationCode: code)
            } catch let error as ASAuthorizationError where error.code == .canceled {
                // Backing out of Apple's sheet is backing out of the delete.
            } catch {
                failure = error.localizedDescription
            }
        } catch {
            failure = error.localizedDescription
        }
    }

    private func appleAuthorizationCode() async throws -> String {
        let authorization = try await withCheckedThrowingContinuation { continuation in
            appleRequest.start { continuation.resume(with: $0) }
        }
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let data = credential.authorizationCode,
              let code = String(data: data, encoding: .utf8) else {
            throw AuthError.server("Apple didn't return a confirmation code.")
        }
        return code
    }
}
