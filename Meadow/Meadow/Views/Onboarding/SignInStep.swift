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
        }
        .meadowKeyboardBar(focus: $focus, order: [.email, .password])
        // The keyboard is already up when the screen arrives — this screen has
        // exactly one job and it starts with typing.
        .onAppear { focus = .email }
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
        }
    }
}
