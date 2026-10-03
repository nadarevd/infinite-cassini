import SwiftUI

/// Returning users. Deliberately the plainest screen in the flow — someone
/// signing in already knows what Meadow is and just wants back in.
struct SignInStep: View {
    var onBack: () -> Void
    /// Carried over from signup's "Log in instead", so an address the server
    /// just recognised is not typed a second time.
    var initialEmail: String = ""
    /// Apple both signs in and signs up, so the flow decides what comes next:
    /// straight in for a returning planter, the profile step for a new one.
    var onAppleSignedIn: () -> Void = {}

    @Environment(AppModel.self) private var model

    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var failure: String?
    @State private var resetting = false
    @State private var needsVerification = false
    @State private var revealsPassword = false
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    /// Not "and not working": while a request is out the button shows its
    /// spinner and ignores taps by itself. Folding that in here greyed the
    /// button out instead, which reads as "something is wrong with the form".
    private var canSubmit: Bool {
        email.contains("@") && password.count >= 8
    }

    var body: some View {
        OnboardingScaffold(
            step: nil,
            title: "Welcome back",
            subtitle: "Your garden is where you left it.",
            continueLabel: "Log in",
            canContinue: canSubmit,
            isBusy: isWorking,
            onBack: onBack,
            onContinue: { Task { await signIn() } }
        ) {
            VStack(alignment: .leading, spacing: Meadow.Space.l) {
                MeadowField(label: "Email", accessory: .clear { email = "" }, hasText: !email.isEmpty,
                            isFocused: focus == .email, onActivate: { focus = .email }) {
                    // Verbatim: as a string key, an address is Markdown and renders as a blue link.
                TextField(String(), text: $email, prompt: Text(verbatim: "you@example.com"))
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

                // The refusal sits on the password, because that is what
                // somebody retypes. A red line floating under the form left
                // them guessing which of the two boxes was wrong.
                MeadowField(label: "Password", helper: failure,
                            status: failure == nil ? .neutral : .error,
                            accessory: .reveal(isRevealed: revealsPassword) { toggleReveal() },
                            hasText: !password.isEmpty,
                            isFocused: focus == .password, onActivate: { focus = .password }) {
                    Group {
                        if revealsPassword {
                            TextField("Password", text: $password)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                        } else {
                            SecureField("Password", text: $password)
                        }
                    }
                    .focused($focus, equals: .password)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit { if canSubmit, !isWorking { Task { await signIn() } } }
                    .accessibilityLabel("Password")
                }
            }

            VStack(alignment: .trailing, spacing: Meadow.Space.m) {
                // Under the password box, where somebody looks the moment the
                // one they tried is refused.
                Button("Forgot password?") { resetting = true }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.accent)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("signin.forgot")

                if needsVerification {
                    // A refusal a person can act on. Better Auth rejects sign-in
                    // for an unverified address, and without this the message is
                    // indistinguishable from a wrong password.
                    MeadowButton(title: "Send the confirmation email again", style: .secondary,
                                 isLoading: isWorking) {
                        Task { await resendVerification() }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.top, -Meadow.Space.m)

            if AppConfig.appleSignInEnabled {
                // Below the form rather than above it: most people coming back
                // typed a password last time, and the box they expect should
                // be the first thing here. An Apple account had no way in from
                // this screen at all, so its owner tried the password form and
                // was refused for a password that never existed.
                VStack(spacing: Meadow.Space.l) {
                    OrDivider()
                    AppleSignInButton(onFinished: onAppleSignedIn, adaptsToScheme: true)
                }
            }
        }
        .meadowKeyboardBar(focus: $focus, order: [.email, .password])
        // The keyboard is already up when the screen arrives — this screen has
        // exactly one job and it starts with typing.
        .onAppear {
            if email.isEmpty { email = initialEmail }
            focus = email.isEmpty ? .email : .password
        }
        // A new attempt clears the old refusal, so the red is never about a
        // password that is no longer in the box.
        .onChange(of: password) { if failure != nil, !needsVerification { failure = nil } }
        .sheet(isPresented: $resetting) {
            PasswordResetSheet(email: email.trimmingCharacters(in: .whitespaces))
        }
    }

    private func toggleReveal() {
        let wasFocused = focus == .password
        revealsPassword.toggle()
        if wasFocused { focus = .password }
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
            model.finishOnboarding()
        } catch {
            // Some refusals arrive with no message at all, which left a red
            // box and nothing saying what was wrong with it.
            let message = error.localizedDescription.trimmingCharacters(in: .whitespacesAndNewlines)
            failure = message.isEmpty ? "That email and password don't match. Try again or reset it." : message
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

/// "──── or ────" between two ways of doing the same thing.
struct OrDivider: View {
    var body: some View {
        HStack(spacing: Meadow.Space.m) {
            rule
            Text("or")
                .font(.footnote)
                .foregroundStyle(Meadow.inkSecondary)
            rule
        }
        .accessibilityHidden(true)
    }

    private var rule: some View {
        Rectangle().fill(Meadow.fieldBorder).frame(height: 1)
    }
}
