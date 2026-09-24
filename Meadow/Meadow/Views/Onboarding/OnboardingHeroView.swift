import SwiftUI

/// The welcome screen, built to the Figma.
///
/// Headline sits just above centre, actions hug the bottom, and the backdrop is
/// generated rather than shipped — see `WelcomeBackdrop`.
struct OnboardingHeroView: View {
    var onTour: () -> Void
    var onSignIn: () -> Void
    var onCreate: () -> Void
    var onSignedIn: () -> Void

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                // The design sets the copy off a share of the height rather
                // than centring it, which sat it a little high.
                Color.clear.frame(height: geo.size.height * 0.34)

                copy.padding(.horizontal, 40)

                Spacer(minLength: 0)

                actions
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background { WelcomeBackdrop() }
        .task {
            // The globe's texture is nine map snapshots and the tour is one
            // tap away, so the work starts while somebody reads this screen.
            // Safe here in a way it is not inside the tour: the backdrop is
            // generated, not a map, so nothing competes with MapKit for the
            // network. After the first run it is a disk read.
            WorldTexture.warm()
        }
        // Light scheme so the status bar draws dark — the top of the backdrop
        // is white, where white status text would be invisible. Every colour
        // on this screen is explicit, so nothing else is affected.
        .preferredColorScheme(.light)
    }

    private var copy: some View {
        VStack(spacing: 10) {
            Text("Every song\nhas a place.")
                .font(.system(size: 57, weight: .bold))
                .tracking(Meadow.tracking(forSize: 57))
                // 63/57 in the design — tighter than the type size.
                .lineSpacing(-2)
                .foregroundStyle(.white)

            Text("Real people plant songs across the city. You have to walk to them. That's it.")
                .font(.system(size: 17))
                .foregroundStyle(.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .shadow(color: .black.opacity(0.28), radius: 18, y: 2)
    }

    /// "Already have an account? **Log in**" as one attributed run — `+` on
    /// `Text` is deprecated in iOS 26.
    private var logInPrompt: AttributedString {
        var prompt = AttributedString("Already have an account? ")
        prompt.foregroundColor = .white.opacity(0.9)
        var action = AttributedString("Log in")
        action.foregroundColor = .white
        action.inlinePresentationIntent = .stronglyEmphasized
        prompt.append(action)
        return prompt
    }

    private var actions: some View {
        VStack(spacing: 12) {
            // The low-commitment path, and the one the design leads with —
            // looking around costs nothing.
            Button(action: onTour) {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill").font(.headline)
                    Text("Take a quick tour").font(.headline)
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(.white, in: Meadow.buttonShape)
            }
            .buttonStyle(.pressable)

            if AppConfig.appleSignInEnabled {
                AppleSignInButton(onFinished: onSignedIn)
                // Apple sign-in skips the account step and its checkbox, so
                // the agreement is stated where the tap happens.
                Text(TermsAgreement.text(prefix: "By continuing, you agree to the"))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
                    .tint(.white)
                    .multilineTextAlignment(.center)
            } else {
                // Sign in with Apple needs the paid programme; the dark slot
                // keeps the composition and still gets people in.
                MeadowDarkButton(title: "Continue with email",
                                 systemImage: "envelope.fill",
                                 action: onCreate)
            }

            Button(action: onSignIn) {
                Text(logInPrompt)
            }
            .font(.system(size: 17))
            .buttonStyle(.pressable)
            .padding(.top, 4)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 22)
    }
}
