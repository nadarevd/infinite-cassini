import SwiftUI

/// The last step of signing up, once confirming an address is required.
///
/// It exists because a sign-up that demands verification returns **no session
/// token** — the account is created and unusable until the email is opened.
/// Without a screen for that, the flow fell into its generic error path and
/// told people "something went wrong" about a sign-up that had just worked.
struct ConfirmEmailStep: View {
    var email: String
    var onSignIn: () -> Void

    @Environment(AppModel.self) private var model
    @State private var isResending = false
    @State private var failure: String?

    var body: some View {
        OnboardingScaffold(
            step: nil,
            title: "Confirm your email",
            subtitle: "Your account is made. One tap in your inbox and Meadow is yours.",
            continueLabel: "I've confirmed it — sign in",
            canContinue: true,
            isBusy: false,
            onBack: nil,
            onContinue: onSignIn
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "envelope.badge.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.meadowGreen)
                    // The address, spelled out. A typo here is the single most
                    // common reason a confirmation never arrives, and this is
                    // the last moment somebody can notice it.
                    Text(email)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("It usually lands within a minute. Check your spam folder before asking for another — the link is only good for a short while.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    Task { await resend() }
                } label: {
                    HStack(spacing: 8) {
                        if isResending { ProgressView().controlSize(.small) }
                        Text(isResending ? "Sending…" : "Send it again")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(Theme.meadowGreen)
                .disabled(isResending)

                if let failure {
                    Text(failure)
                        .font(Meadow.helper)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("Wrong address? Sign in once you've confirmed, or start again from the sign-in screen.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func resend() async {
        guard let auth = model.auth else { return }
        isResending = true
        failure = nil
        defer { isResending = false }
        do {
            try await auth.resendVerification(email: email)
            model.toasts.show("Sent again — check your inbox", symbol: "envelope.fill")
        } catch {
            failure = error.localizedDescription
        }
    }
}
