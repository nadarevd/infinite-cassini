import SwiftUI
import AuthenticationServices

/// Sign in with Apple.
///
/// ⚠️ Requires the **paid** Apple Developer Program: the capability has to be
/// enabled on the App ID, and the `com.apple.developer.applesignin` entitlement
/// signed into the build. A Personal Team cannot sign that entitlement — adding
/// it to the target breaks device builds outright — so the button is hidden
/// behind `AppConfig.appleSignInEnabled` until enrolment. See
/// `Meadow.entitlements` for the two steps to switch it on.
struct AppleSignInButton: View {
    var onFinished: () -> Void
    /// Follow the colour scheme instead of always drawing black. The hero
    /// forces light over its photo, so black is right there; the log-in and
    /// account screens sit on the v2 paper, which is near-black in dark mode.
    var adaptsToScheme = false
    /// A capsule, as on the v3 welcome, rather than the rounded action.
    var isPill = false

    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var failure: String?
    @State private var appleRequest = AppleIDRequest()
    /// From Apple handing back a token until the account and profile load.
    @State private var isSigningIn = false

    var body: some View {
        VStack(spacing: 8) {
            // Custom rather than `SignInWithAppleButton`: the system button
            // sizes its label from its height, which made it shout next to the
            // other actions. Apple's guidelines allow a custom button that
            // keeps the logo, the wording and black-on-white contrast.
            MeadowDarkButton(title: "Continue with Apple", systemImage: "apple.logo",
                             isLoading: isSigningIn,
                             inverted: adaptsToScheme && colorScheme == .dark, isPill: isPill) {
                appleRequest.start { handle($0) }
            }
            .accessibilityLabel("Continue with Apple")

            if let failure {
                Text(failure)
                    .font(Meadow.helper)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func handle(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .failure(let error):
            // Cancelling maps to nothing: it isn't an error worth shouting about.
            failure = FriendlyError.message(for: error, context: .appleSignIn)

        case .success(let authorization):
            guard
                let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                let tokenData = credential.identityToken,
                let token = String(data: tokenData, encoding: .utf8)
            else {
                failure = FriendlyError.appleFailed
                return
            }

            let name = credential.fullName.map {
                [$0.givenName, $0.familyName].compactMap { $0 }.joined(separator: " ")
            }?.trimmingCharacters(in: .whitespaces)

            failure = nil
            isSigningIn = true
            Task {
                defer { isSigningIn = false }
                guard let auth = model.auth else {
                    failure = FriendlyError.message(for: AuthError.notConfigured, context: .appleSignIn)
                    return
                }
                do {
                    try await auth.signInWithApple(
                        identityToken: token,
                        fullName: (name?.isEmpty == false) ? name : nil)
                    await model.didSignIn()
                    onFinished()
                } catch {
                    failure = FriendlyError.message(for: error, context: .appleSignIn)
                }
            }
        }
    }
}

/// Runs one Sign in with Apple request and hands back the result.
///
/// `ASAuthorizationController` holds its delegate weakly, so this object has
/// to outlive the request — the view keeps it in `@State`.
@MainActor
final class AppleIDRequest: NSObject, ASAuthorizationControllerDelegate,
                            ASAuthorizationControllerPresentationContextProviding {
    private var completion: ((Result<ASAuthorization, Error>) -> Void)?

    func start(_ completion: @escaping (Result<ASAuthorization, Error>) -> Void) {
        self.completion = completion
        let request = ASAuthorizationAppleIDProvider().createRequest()
        // Apple only ever returns the name on the *first* authorisation for an
        // App ID, so it has to be captured then or never.
        request.requestedScopes = [.fullName, .email]
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    nonisolated func authorizationController(controller: ASAuthorizationController,
                                             didCompleteWithAuthorization authorization: ASAuthorization) {
        MainActor.assumeIsolated { finish(.success(authorization)) }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController,
                                             didCompleteWithError error: Error) {
        MainActor.assumeIsolated { finish(.failure(error)) }
    }

    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            if let window = scenes.lazy.compactMap(\.keyWindow).first { return window }
            // Sign in is only ever started from a visible screen, so there is
            // always a scene; a window on it is the documented fallback.
            guard let scene = scenes.first else {
                preconditionFailure("Sign in with Apple presented with no window scene")
            }
            return ASPresentationAnchor(windowScene: scene)
        }
    }

    private func finish(_ result: Result<ASAuthorization, Error>) {
        completion?(result)
        completion = nil
    }
}

/// Build-time switches for capabilities that need the paid programme.
enum AppConfig {
    /// Flip to `true` after: (1) enabling Sign in with Apple on the App ID at
    /// developer.apple.com, and (2) setting
    /// `CODE_SIGN_ENTITLEMENTS = Meadow.entitlements` on the target.
    static let appleSignInEnabled = true
}
