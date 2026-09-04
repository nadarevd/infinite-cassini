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

    private var canSubmit: Bool {
        !isWorking && email.contains("@") && password.count >= 8
    }

    var body: some View {
        OnboardingScaffold(
            progress: 0,
            title: "Welcome back",
            subtitle: "Your garden is where you left it.",
            onBack: onBack,
            canContinue: canSubmit,
            isBusy: isWorking,
            continueLabel: "Sign in",
            onContinue: { Task { await signIn() } }
        ) {
            MeadowField {
                TextField("Email", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            MeadowField {
                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .onSubmit { if canSubmit { Task { await signIn() } } }
            }

            if let failure {
                Text(failure)
                    .font(Meadow.helper)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
        }
    }
}
