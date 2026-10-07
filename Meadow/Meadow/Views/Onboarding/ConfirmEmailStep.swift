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
    /// Back to the very beginning, for an address typed wrong.
    var onStartAgain: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var isResending = false
    @State private var failure: String?

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: Meadow.Space.xxl)

            // Centred in the screen with no nav bar: there is nothing to go
            // back to — the account exists — and nothing left to fill in.
            VStack(alignment: .leading, spacing: Meadow.Space.l) {
                Image(systemName: "envelope.fill")
                    .font(.title2)
                    .foregroundStyle(Meadow.accent)
                    .frame(width: 72, height: 72)
                    .background(Meadow.accent.opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Meadow.Space.s) {
                    Text("Check your email")
                        .font(Meadow.headline(30))
                        .tracking(Meadow.tracking(forSize: 30))
                        .foregroundStyle(Meadow.ink)
                        .accessibilityAddTraits(.isHeader)
                    // The address, spelled out. A typo here is the single most
                    // common reason a confirmation never arrives, and this is
                    // the last moment somebody can notice it.
                    Text("We sent a link to \(email). Tap it and Meadow is yours.")
                        .font(.subheadline)
                        .foregroundStyle(Meadow.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button(action: onStartAgain) {
                    Text(Self.startAgainPrompt)
                        .font(.footnote)
                        .foregroundStyle(Meadow.inkSecondary)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("confirm.startAgain")

                if let failure {
                    Label(failure, systemImage: "exclamationmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(Meadow.statusError)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Meadow.margin)

            Spacer(minLength: Meadow.Space.xxl)

            VStack(spacing: Meadow.Space.s) {
                MeadowButton(title: "Open Mail") {
                    if let url = URL(string: "message://") { openURL(url) }
                }
                .accessibilityIdentifier("confirm.openMail")

                MeadowButton(title: "Send it again", style: .plain, isLoading: isResending) {
                    Task { await resend() }
                }
                .accessibilityIdentifier("confirm.resend")

                // Once the link is tapped the account is live; signing in is
                // the way in from here.
                Button("Confirmed it? Log in", action: onSignIn)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Meadow.inkSecondary)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("confirm.signIn")
            }
            .padding(.horizontal, Meadow.margin)
            .padding(.bottom, Meadow.Space.s)
        }
        .background(Meadow.paper.ignoresSafeArea())
    }

    private static var startAgainPrompt: AttributedString {
        var prompt = AttributedString("Wrong address? ")
        var link = AttributedString("Start again")
        link.foregroundColor = Meadow.accent
        link.font = .footnote.weight(.semibold)
        prompt.append(link)
        return prompt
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
            failure = FriendlyError.message(for: error, context: .resendVerification)
        }
    }
}
