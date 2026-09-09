import SwiftUI

/// "I forgot my password."
///
/// Its absence was a bigger problem than it looks: an account with no recovery
/// path is an account somebody loses permanently, and once Meadow+ is on it,
/// that is a refund and a support thread rather than an inconvenience.
///
/// The new password itself is chosen on a web page, not here. Handling it in
/// the app would mean a universal link, which needs a signed
/// `apple-app-site-association` file — and, worse, would mean somebody who
/// deleted the app because they could not get in has no way back at all.
struct PasswordResetSheet: View {
    /// Prefilled from whatever they already typed on the sign-in screen.
    var email: String

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var address = ""
    @State private var isWorking = false
    @State private var didSend = false
    @State private var failure: String?
    @FocusState private var focused: Bool

    private var canSubmit: Bool {
        !isWorking && address.contains("@") && address.contains(".")
    }

    var body: some View {
        NavigationStack {
            Group {
                if didSend { sent } else { form }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .navigationTitle(didSend ? "Check your email" : "Reset password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(didSend ? "Done" : "Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .onAppear {
            address = email
            focused = address.isEmpty
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("We'll email you a link to choose a new one. It works for an hour.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            MeadowField(isFocused: focused, onActivate: { focused = true }) {
                TextField("Email", text: $address)
                    .focused($focused)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { if canSubmit { Task { await send() } } }
                    .accessibilityLabel("Email address")
            }

            if let failure {
                Text(failure)
                    .font(Meadow.helper)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                Task { await send() }
            } label: {
                HStack(spacing: 8) {
                    if isWorking { ProgressView().controlSize(.small).tint(.white) }
                    Text(isWorking ? "Sending…" : "Send the link")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(Theme.meadowGreen)
            .disabled(!canSubmit)

            Spacer(minLength: 0)
        }
    }

    private var sent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "envelope.badge")
                .font(.system(size: 34))
                .foregroundStyle(Theme.meadowGreen)
            // Never says whether the address had an account. Confirming that
            // would turn this screen into a way to find out who has one.
            Text("If **\(address)** has a Meadow account, a reset link is on its way.")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Text("It can take a minute. Check your spam folder before asking for another — the link is only good for an hour.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func send() async {
        guard let auth = model.auth else {
            failure = "No backend is configured for this build."
            return
        }
        isWorking = true
        failure = nil
        defer { isWorking = false }
        do {
            try await auth.requestPasswordReset(email: address.trimmingCharacters(in: .whitespaces))
            didSend = true
        } catch {
            failure = error.localizedDescription
        }
    }
}
