import SwiftUI

/// Returning users. Deliberately the plainest screen in the flow — someone
/// signing in already knows what Meadow is and just wants back in.
struct SignInStep: View {
    var onBack: () -> Void

    @Environment(AppModel.self) private var model

    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var failure: String?
    @State private var resetting = false
    @State private var needsVerification = false
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    private var canSubmit: Bool {
        !isWorking && email.contains("@") && password.count >= 8
    }

    var body: some View {
        OnboardingScaffold(
            step: nil,
            title: "Welcome back",
            subtitle: "Your garden is where you left it.",
            continueLabel: "Sign in",
            canContinue: canSubmit,
            isBusy: isWorking,
            onBack: onBack,
            onContinue: { Task { await signIn() } }
        ) {
            MeadowField(isFocused: focus == .email, onActivate: { focus = .email }) {
                TextField("Email", text: $email)
                    .focused($focus, equals: .email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    // Return moves on rather than dismissing the keyboard and
                    // leaving you to hunt for the next box.
                    .onSubmit { focus = .password }
                    .accessibilityLabel("Email address")
            }

            MeadowField(isFocused: focus == .password, onActivate: { focus = .password }) {
                SecureField("Password", text: $password)
                    .focused($focus, equals: .password)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit { if canSubmit { Task { await signIn() } } }
                    .accessibilityLabel("Password")
            }

            if let failure {
                Text(failure)
                    .font(Meadow.helper)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Under the password box, where somebody looks the moment the one
            // they tried is refused.
            Button("Forgot your password?") { resetting = true }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.meadowGreen)
                .padding(.top, 2)

            if needsVerification {
                // A refusal a person can act on. Better Auth rejects sign-in
                // for an unverified address, and without this the message is
                // indistinguishable from a wrong password.
                Button {
                    Task { await resendVerification() }
                } label: {
                    Label("Send the confirmation email again", systemImage: "envelope.arrow.triangle.branch")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(Theme.meadowGreen)
            }
        }
        .meadowKeyboardBar(focus: $focus, order: [.email, .password])
        // The keyboard is already up when the screen arrives — this screen has
        // exactly one job and it starts with typing.
        .onAppear { focus = .email }
        .sheet(isPresented: $resetting) {
            PasswordResetSheet(email: email.trimmingCharacters(in: .whitespaces))
        }
    }

    private func signIn() async {
        guard let auth = model.auth else {
            failure = "No backend is configured for this build."
            return
        }
        isWorking = true
        failure = nil
        defer { isWorking = false }

        do {
            try await auth.signIn(email: email.trimmingCharacters(in: .whitespaces),
                                  password: password)
            await model.didSignIn()
            model.settings.hasOnboarded = true
        } catch {
            failure = error.localizedDescription
            // Better Auth says so in the message; there is no typed error to
            // match on, so the wording is the signal.
            let text = error.localizedDescription.lowercased()
            needsVerification = text.contains("verif")
        }
    }

    private func resendVerification() async {
        guard let auth = model.auth else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await auth.resendVerification(email: email.trimmingCharacters(in: .whitespaces))
            failure = nil
            needsVerification = false
            model.toasts.show("Confirmation email sent", symbol: "envelope.fill")
        } catch {
            failure = error.localizedDescription
        }
    }
}
