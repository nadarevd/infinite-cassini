import SwiftUI

/// The whole first-run experience: hero → tour → one question per screen →
/// permissions → the map.
///
/// The coordinator owns the answers so any step can be revisited without the
/// user retyping, and so account creation happens once, at the end, rather than
/// halfway through.
struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var signupArtwork

    enum Stage: Equatable {
        case hero
        case tour
        case signIn
        /// A funnel question. The set and order live in `OnboardingStep`.
        case step(OnboardingStep)
        case creating
        /// The account exists and is waiting on a confirmed email address.
        case confirmEmail
    }

    @State private var stage: Stage = .hero
    @State private var previous: [Stage] = []
    /// Which way the flow last moved, so entrances come from the right side.
    @State private var goingForward = true

    // Answers, held until the account is created in one shot at the end.
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var handle = ""
    /// Once the handle is typed in, it stops tracking the display name.
    @State private var handleEdited = false
    @State private var avatarImage: UIImage?
    @State private var bannerImage: UIImage?
    /// The song pinned to the profile. Optional — the step can be skipped.
    @State private var favoriteTrack: MusicTrack?
    @FocusState private var accountFocus: AccountField?
    @State private var revealsPassword = false
    /// Starts on whatever the app already uses, so the step confirms a default
    /// rather than demanding a decision.
    @State private var catalogProvider: MusicProviderKind = .previewCatalog
    @State private var failure: String?
    /// Guideline 1.2: an app with user content must have people accept terms
    /// that forbid objectionable content before they can post any.
    @State private var acceptedTerms = false

    /// Advances to whatever comes next in `OnboardingStep.order`, or creates
    /// the account when the sequence runs out — so adding a final step needs
    /// no change here.
    private func advance(from step: OnboardingStep) {
        if let next = step.next {
            go(.step(next))
        } else {
            Task { await createAccount() }
        }
    }

    var body: some View {
        Group {
            switch stage {
            case .hero:
                OnboardingHeroView(
                    onTour: { go(.tour) },
                    onSignIn: { go(.signIn) },
                    onCreate: { startFunnel() },
                    onSignedIn: { finishAppleSignIn() })

            case .tour:
                OnboardingTourView(onFinish: { startFunnel() }, onSignIn: { go(.signIn) })

            case .signIn:
                SignInStep(onBack: back)

            case .step(let step):
                switch step {
                case .account:
                    OnboardingScaffold(
                        step: step, title: step.title, subtitle: step.subtitle,
                        continueLabel: step.continueLabel,
                        canContinue: isSatisfied(step),
                        onBack: back,
                        onContinue: { advance(from: step) }
                    ) {
                        accountFields
                    } footer: {
                        // Somebody who already has an account and tapped the
                        // wrong button should not have to go back to find it.
                        Button { go(.signIn) } label: {
                            Text(Self.logInPrompt)
                                .font(.footnote)
                                .foregroundStyle(Meadow.inkSecondary)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("signup.login")
                    }
                    .meadowKeyboardBar(focus: $accountFocus, order: [.email, .password])
                case .profile:
                    SignupProfileView(
                        displayName: $displayName, handle: $handle, handleEdited: $handleEdited,
                        avatarImage: $avatarImage, bannerImage: $bannerImage,
                        onBack: back, onContinue: { advance(from: step) })
                case .song:
                    SignupSongView(track: $favoriteTrack, provider: catalogProvider,
                                   onBack: back, onContinue: { advance(from: step) })
                case .catalog:
                    SignupCatalogView(provider: $catalogProvider,
                                      onBack: back, onContinue: { advance(from: step) })
                case .permissions:
                    SignupPermissionsView(
                        displayName: displayName, avatarImage: avatarImage,
                        onBack: back, onContinue: { advance(from: step) })
                case .launch:
                    SignupLaunchView(onBack: back, onContinue: { advance(from: step) })
                }

            case .creating:
                OnboardingCreatingView()
            case .confirmEmail:
                ConfirmEmailStep(email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                                 onSignIn: { go(.signIn) },
                                 onStartAgain: startAgain)
            }
        }
        .transition(reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: goingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: goingForward ? .leading : .trailing).combined(with: .opacity)))
        .animation(reduceMotion ? nil : Meadow.Motion.move(0.3), value: stage)
        .alert("Something went wrong", isPresented: .init(
            get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    // MARK: - Navigation

    /// From the confirm-email screen, for a mistyped address. The account
    /// that was made is left unconfirmed, and its saved draft is kept in case
    /// the address was right after all and the link is tapped later.
    private func startAgain() {
        goingForward = false
        previous = []
        stage = .hero
    }

    private func startFunnel() {
        guard let first = OnboardingStep.order.first else { return }
        go(.step(first))
    }

    /// Apple sign-in both creates accounts and signs into existing ones. A
    /// returning planter goes straight in; a new one still owes the funnel,
    /// or they land on a profile with a server-made handle and nothing else.
    /// The account step is skipped because Apple already supplied credentials.
    private func finishAppleSignIn() {
        guard let me = model.me, me.joinedAt > .now.addingTimeInterval(-10 * 60) else {
            model.settings.hasOnboarded = true
            return
        }
        displayName = me.displayName
        handle = me.handle
        handleEdited = true
        go(.step(.profile))
    }

    private func isSatisfied(_ step: OnboardingStep) -> Bool {
        switch step {
        case .account:
            return email.contains("@") && email.contains(".") && password.count >= 8 && acceptedTerms
        case .profile:
            return SignupIdentity.isValid(name: displayName, handle: handle)
        case .song, .catalog, .permissions, .launch:
            return true
        }
    }

    /// One `Text`, so it is one element to VoiceOver and wraps as a sentence.
    private static var logInPrompt: AttributedString {
        var prompt = AttributedString("Already have an account? ")
        var link = AttributedString("Log in")
        link.foregroundColor = Meadow.accent
        link.font = .footnote.weight(.semibold)
        prompt.append(link)
        return prompt
    }

    private func go(_ next: Stage) {
        goingForward = true
        previous.append(stage)
        stage = next
    }

    private func back() {
        guard let last = previous.popLast() else { return }
        goingForward = false
        stage = last
    }

    // MARK: - Credentials (kept separate from the personal signup screens)

    private enum AccountField { case email, password }

    @ViewBuilder
    private var accountFields: some View {
        // Both credentials in one form: AutoFill and the Keychain save
        // prompt only work when they can see the pair together.
        VStack(alignment: .leading, spacing: Meadow.Space.l) {
            MeadowField(label: "Email", helper: emailHelper.text, status: emailHelper.status,
                        accessory: .clear { email = "" }, hasText: !email.isEmpty,
                        isFocused: accountFocus == .email,
                        onActivate: { accountFocus = .email }) {
                // Verbatim: as a string key, an address is Markdown and renders as a blue link.
                TextField(String(), text: $email, prompt: Text(verbatim: "you@example.com"))
                    .focused($accountFocus, equals: .email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .onSubmit { accountFocus = .password }
                    .accessibilityLabel("Email address")
            }
            .staggered(0)

            MeadowField(label: "Password", helper: passwordHelper.text, status: passwordHelper.status,
                        accessory: .reveal(isRevealed: revealsPassword) { togglePasswordReveal() },
                        hasText: !password.isEmpty,
                        isFocused: accountFocus == .password,
                        onActivate: { accountFocus = .password }) {
                Group {
                    if revealsPassword {
                        TextField("At least 8 characters", text: $password)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    } else {
                        SecureField("At least 8 characters", text: $password)
                    }
                }
                .focused($accountFocus, equals: .password)
                .textContentType(.newPassword)
                .submitLabel(.done)
                .onSubmit { accountFocus = nil }
                .accessibilityLabel("Password, at least 8 characters")
            }
            .staggered(1)
        }
        SignupConsent(isAccepted: $acceptedTerms)
            .padding(.top, -Meadow.Space.s)
            .staggered(2)
    }

    /// Swapping `SecureField` for `TextField` drops focus, so it is handed
    /// straight back — otherwise peeking at a password closes the keyboard.
    private func togglePasswordReveal() {
        let wasFocused = accountFocus == .password
        revealsPassword.toggle()
        if wasFocused { accountFocus = .password }
    }

    private var isEmailValid: Bool { email.contains("@") && email.contains(".") }

    /// Judged only once somebody has left the field. Calling an address
    /// invalid while it is still being typed is scolding, not help.
    private var emailHelper: (text: String, status: MeadowFieldStatus) {
        if !email.isEmpty, accountFocus != .email, !isEmailValid {
            return ("That doesn't look like an email address.", .error)
        }
        return ("Never shown on your profile.", .neutral)
    }

    /// Counts down rather than repeating the rule, so the line says how close
    /// somebody is instead of what they already read.
    private var passwordHelper: (text: String, status: MeadowFieldStatus) {
        if password.isEmpty { return ("At least 8 characters.", .neutral) }
        let missing = 8 - password.count
        if missing > 0 {
            return (missing == 1 ? "1 more character." : "\(missing) more characters.", .neutral)
        }
        return ("Good to go.", .valid)
    }

    // MARK: - Account creation

    private func createAccount() async {
        guard stage != .creating else { return }
        stage = .creating
        do {
            if let auth = model.auth {
                // Profile/photo saving can fail after authentication succeeds.
                // Retrying must finish that account, not attempt a second signup.
                if !auth.isSignedIn {
                    let outcome = try await auth.signUp(
                        email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                        password: password,
                        displayName: SignupIdentity.cleanName(displayName))

                    // The account exists but has no session until the address
                    // is confirmed, so there is nothing to write a profile
                    // onto and nothing has gone wrong. Anything further here
                    // would fail on a missing session and report *that*, which
                    // is how a successful sign-up came to read as an error.
                    if outcome == .needsVerification {
                        // Everything after this point needs a session, and
                        // there is not one until the address is confirmed. The
                        // answers are put somewhere durable so the first
                        // sign-in can finish the job — otherwise four screens
                        // of setup are silently discarded and the person
                        // arrives at a placeholder avatar and a handle made up
                        // from their email.
                        PendingProfileDraft.save(
                            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                            handle: handle,
                            displayName: SignupIdentity.cleanName(displayName),
                            favoriteTrack: favoriteTrack,
                            provider: catalogProvider,
                            avatar: avatarImage,
                            banner: bannerImage)
                        stage = .confirmEmail
                        return
                    }
                }
                await model.didSignIn()
            } else if model.me == nil {
                await model.reloadProfile()
            }
            try await applyProfileDetails()
            PendingProfileDraft.clear()
            model.settings.hasOnboarded = true
        } catch {
            failure = error.localizedDescription
            // Keep the draft and let the person retry, edit, or remove a photo.
            let recovery: OnboardingStep = model.auth.map { $0.isSignedIn } == false ? .account : .permissions
            stage = .step(recovery)
            previous = [.hero] + OnboardingStep.order.prefix(recovery.index).map { .step($0) }
        }
    }

    /// Handle and photo aren't part of sign-up, so they're written straight
    /// after the account exists.
    private func applyProfileDetails() async throws {
        guard var me = model.me else { throw SignupSaveError.profileUnavailable }
        guard SignupIdentity.isValid(name: displayName, handle: handle) else {
            throw SignupSaveError.invalidIdentity
        }
        me.handle = handle
        me.displayName = SignupIdentity.cleanName(displayName)
        if let avatarImage {
            guard let data = avatarImage.jpegData(compressionQuality: 0.9) else {
                throw SignupSaveError.photoUnavailable
            }
            me.avatarURL = try await model.media.store(data, kind: .avatar, for: me.id)
        }
        if let bannerImage {
            guard let data = bannerImage.jpegData(compressionQuality: 0.9) else {
                throw SignupSaveError.photoUnavailable
            }
            me.bannerURL = try await model.media.store(data, kind: .banner, for: me.id)
        }
        // Stored in `profiles.favorite_track`. It only reads back once the
        // server's 008 migration has rebuilt `profiles_with_stats`.
        me.favoriteTrack = favoriteTrack
        model.settings.provider = catalogProvider
        try await model.saveOnboardingProfile(me)
    }

    private enum SignupSaveError: LocalizedError {
        case profileUnavailable, invalidIdentity, photoUnavailable

        var errorDescription: String? {
            switch self {
            case .profileUnavailable: return "Your profile couldn't be loaded. Your details are still here; please try again."
            case .invalidIdentity: return "Go back and check your display name and handle before continuing."
            case .photoUnavailable: return "That photo couldn't be saved. Go back to choose another, or continue without one."
            }
        }
    }

}

/// Brand takeover while the account is created, so the wait reads as intention.
struct OnboardingCreatingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        ZStack {
            Meadow.accent.ignoresSafeArea()

            VStack(spacing: 22) {
                MeadowMark(height: 62, tint: Meadow.onAccent)
                    .scaleEffect(reduceMotion ? 1 : pulse ? 1.04 : 0.96)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
                Text("Planting your garden…")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Meadow.onAccent)
            }
        }
        .onAppear { pulse = true }
    }
}

/// The terms line shown wherever an account can be created.
///
/// Built as an `AttributedString` because `Text` does not parse a markdown
/// link whose URL arrives through string interpolation.
enum TermsAgreement {
    static func text(prefix: String) -> AttributedString {
        let markdown = "\(prefix) [Terms of Use](\(APIConfig.webURL)/terms) and "
            + "[Privacy Policy](\(APIConfig.webURL)/privacy). "
            + "Meadow has no tolerance for abusive people or objectionable content."
        return (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}
