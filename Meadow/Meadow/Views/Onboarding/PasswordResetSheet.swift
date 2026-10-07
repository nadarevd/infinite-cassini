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
        // The same frame as the sign-in screen it opens from, so the sheet
        // reads as the next step of logging in rather than a settings page.
        Group {
            if didSend {
                OnboardingScaffold(
                    step: nil,
                    title: "Check your email",
                    continueLabel: "Done",
                    onContinue: { dismiss() }
                ) {
                    sent
                }
            } else {
                OnboardingScaffold(
                    step: nil,
                    title: "Reset password",
                    subtitle: "We'll email you a link to choose a new one. It works for an hour.",
                    continueLabel: "Send the link",
                    canContinue: canSubmit,
                    isBusy: isWorking,
                    continueIdentifier: "reset.send",
                    onBack: { dismiss() },
                    onContinue: { Task { await send() } }
                ) {
                    form
                }
            }
        }
        .presentationDetents([.large])
        .onAppear {
            address = email
            focused = true
        }
    }

    private var form: some View {
        MeadowField(label: "Email", helper: failure, status: failure == nil ? .neutral : .error,
                    accessory: .clear { address = "" }, hasText: !address.isEmpty,
                    isFocused: focused, onActivate: { focused = true }) {
            // Verbatim: as a string key, an address is Markdown and renders as a blue link.
                TextField(String(), text: $address, prompt: Text(verbatim: "you@example.com"))
                .focused($focused)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit { if canSubmit { Task { await send() } } }
                .accessibilityLabel("Email address")
        }
    }

    private var sent: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.m) {
            // Never says whether the address had an account. Confirming that
            // would turn this screen into a way to find out who has one.
            Text("If **\(address)** has a Meadow account, a reset link is on its way.")
                .font(.subheadline)
                .foregroundStyle(Meadow.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("It can take a minute. Check your spam folder before asking for another — the link is only good for an hour.")
                .font(.footnote)
                .foregroundStyle(Meadow.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func send() async {
        guard let auth = model.auth else {
            failure = FriendlyError.message(for: AuthError.notConfigured, context: .passwordReset)
            return
        }
        isWorking = true
        failure = nil
        defer { isWorking = false }
        do {
            try await auth.requestPasswordReset(email: address.trimmingCharacters(in: .whitespaces))
            didSend = true
        } catch {
            failure = FriendlyError.message(for: error, context: .passwordReset)
        }
    }
}
