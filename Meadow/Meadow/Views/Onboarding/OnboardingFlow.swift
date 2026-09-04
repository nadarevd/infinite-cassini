import SwiftUI
import PhotosUI

/// The whole first-run experience: hero → tour → one question per screen →
/// permissions → the map.
///
/// The coordinator owns the answers so any step can be revisited without the
/// user retyping, and so account creation happens once, at the end, rather than
/// halfway through.
struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model

    enum Stage: Equatable {
        case hero
        case tour
        case signIn
        /// A funnel question. The set and order live in `OnboardingStep`.
        case step(OnboardingStep)
        case creating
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
    @State private var avatarItem: PhotosPickerItem?
    @State private var failure: String?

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
                    onSignedIn: { model.settings.hasOnboarded = true })

            case .tour:
                OnboardingTourView(onFinish: { startFunnel() }, onSignIn: { go(.signIn) })

            case .signIn:
                SignInStep(onBack: back)

            case .step(let step):
                // One scaffold for every question; the case below supplies
                // only the field, so a new step is a case and a view.
                OnboardingScaffold(
                    progress: step.progress,
                    title: step.title,
                    subtitle: step.subtitle,
                    onBack: step.isFirst ? back : back,
                    canContinue: isSatisfied(step),
                    isBusy: false,
                    continueLabel: step.continueLabel ?? skipLabel(for: step),
                    onContinue: { advance(from: step) }
                ) {
                    fields(for: step)
                }

            case .creating:
                OnboardingCreatingView()
            }
        }
        .transition(.asymmetric(
            insertion: .move(edge: goingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: goingForward ? .leading : .trailing).combined(with: .opacity)))
        .animation(Meadow.Motion.move(0.3), value: stage)
        .alert("Something went wrong", isPresented: .init(
            get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    // MARK: - Navigation

    private func startFunnel() {
        guard let first = OnboardingStep.order.first else { return }
        go(.step(first))
    }

    /// A step with nothing required yet still needs a way forward.
    private func skipLabel(for step: OnboardingStep) -> String? {
        step == .photo && avatarImage == nil ? "Skip for now" : nil
    }

    private func isSatisfied(_ step: OnboardingStep) -> Bool {
        switch step {
        case .account:
            return email.contains("@") && email.contains(".") && password.count >= 8
        case .identity:
            return !displayName.trimmingCharacters(in: .whitespaces).isEmpty && handle.count >= 3
        case .photo, .permissions:
            return true
        }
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

    // MARK: - Step content
    //
    // Only the input for each question lives here — title, subtitle, progress,
    // validation and navigation are all handled by the scaffold and the step
    // model, so rewriting a step means rewriting one branch.

    @ViewBuilder
    private func fields(for step: OnboardingStep) -> some View {
        switch step {
        case .account:
            // Both credentials in one form: AutoFill and the Keychain save
            // prompt only work when they can see the pair together.
            VStack(spacing: 12) {
                MeadowField {
                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                }
                .staggered(0)

                MeadowField {
                    SecureField("Password", text: $password)
                        .textContentType(.newPassword)
                        .submitLabel(.next)
                }
                .staggered(1)
            }
            MeadowReassurance(text: "At least 8 characters. Your email is never shown to other planters.")
                .staggered(2)

        case .identity:
            VStack(spacing: 12) {
                MeadowField(label: "Display name") {
                    TextField("Alex", text: $displayName)
                        .textContentType(.name)
                        .submitLabel(.next)
                        .onChange(of: displayName) { _, new in
                            // The handle follows the name until it's touched.
                            if !handleEdited { handle = Self.suggestHandle(from: new) }
                        }
                }
                .staggered(0)

                MeadowField(label: "Handle") {
                    HStack(spacing: 2) {
                        Text("@").foregroundStyle(Meadow.inkSecondary)
                        TextField("handle", text: $handle)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.next)
                            .onChange(of: handle) { _, new in
                                handleEdited = true
                                handle = String(new.lowercased()
                                    .filter { $0.isLetter || $0.isNumber || $0 == "_" }
                                    .prefix(20))
                            }
                    }
                }
                .staggered(1)
            }
            MeadowReassurance(text: "Your handle is how people find you. Both can change later.",
                              symbol: "at")
                .staggered(2)

        case .photo:
            PhotosPicker(selection: $avatarItem, matching: .images, photoLibrary: .shared()) {
                ZStack {
                    RoundedRectangle(cornerRadius: Meadow.cardRadius, style: .continuous)
                        .fill(Meadow.surface)
                        .overlay(RoundedRectangle(cornerRadius: Meadow.cardRadius, style: .continuous)
                            .stroke(Meadow.border, lineWidth: 1))

                    if let avatarImage {
                        Image(uiImage: avatarImage)
                            .resizable().scaledToFill()
                            .clipShape(RoundedRectangle(cornerRadius: Meadow.cardRadius, style: .continuous))
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "photo.badge.plus").font(.system(size: 34))
                            Text("Choose a photo").font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(Meadow.inkSecondary)
                    }
                }
                .frame(height: 260)
                .clipped()
            }
            .buttonStyle(.pressable)
            .staggered(0)
            .onChange(of: avatarItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        withAnimation(Meadow.Motion.enter()) {
                            avatarImage = image.normalizedUpright()
                        }
                    }
                }
            }

        case .permissions:
            PermissionCard(
                symbol: "location.fill",
                title: "Location",
                detail: "Seeds only appear within \(Int(GameRules.discoveryRadius))m of you. Read while the app is open, never in the background.",
                isGranted: model.location.authorizationStatus == .authorizedWhenInUse
                    || model.location.authorizationStatus == .authorizedAlways
            ) {
                model.location.requestPermission()
            }
            .staggered(0)

            PermissionCard(
                symbol: "bell.fill",
                title: "Notifications",
                detail: "Only when someone picks up a seed you planted, or one is about to expire.",
                isGranted: model.settings.notificationsEnabled
            ) {
                Task {
                    let granted = await NotificationService.requestPermission()
                    model.settings.notificationsEnabled = granted
                }
            }
            .staggered(1)

            MeadowReassurance(text: "Both can be changed later in Settings.",
                              symbol: "gearshape.fill")
                .staggered(2)
        }
    }

    // MARK: - Account creation

    private func createAccount() async {
        guard let auth = model.auth else {
            // No server configured: this build runs on the local demo world.
            await finishLocally()
            return
        }

        stage = .creating
        do {
            try await auth.signUp(email: email.trimmingCharacters(in: .whitespaces),
                                  password: password,
                                  displayName: displayName.trimmingCharacters(in: .whitespaces))
            await model.didSignIn()
            await applyProfileDetails()
            model.settings.hasOnboarded = true
        } catch {
            failure = error.localizedDescription
            stage = .step(.account)
        }
    }

    /// Handle and photo aren't part of sign-up, so they're written straight
    /// after the account exists.
    private func applyProfileDetails() async {
        guard var me = model.me else { return }
        if handle.count >= 3 { me.handle = handle }
        if !displayName.isEmpty { me.displayName = displayName }

        if let avatarImage, let data = avatarImage.jpegData(compressionQuality: 0.95) {
            if let url = try? await model.media.store(data, kind: .avatar, for: me.id) {
                me.avatarURL = url
            }
        }
        await model.updateProfile(me)
    }

    private func finishLocally() async {
        if var me = model.me {
            if !displayName.isEmpty { me.displayName = displayName }
            if handle.count >= 3 { me.handle = handle }
            if let avatarImage, let data = avatarImage.jpegData(compressionQuality: 0.95),
               let url = try? await model.media.store(data, kind: .avatar, for: me.id) {
                me.avatarURL = url
            }
            await model.updateProfile(me)
        }
        model.settings.hasOnboarded = true
    }

    private static func suggestHandle(from name: String) -> String {
        String(name.lowercased().filter { $0.isLetter || $0.isNumber }.prefix(20))
    }
}

/// One permission, explained in the user's terms before the system asks.
private struct PermissionCard: View {
    var symbol: String
    var title: String
    var detail: String
    var isGranted: Bool
    var action: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Meadow.accent)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Meadow.ink)
                Text(detail)
                    .font(Meadow.helper)
                    .foregroundStyle(Meadow.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Button(action: action) {
                Text(isGranted ? "Allowed" : "Allow")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isGranted ? Meadow.inkSecondary : Meadow.onAccent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(isGranted ? Meadow.surfaceRaised : Meadow.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isGranted)
        }
        .padding(16)
        .background(Meadow.surface,
                    in: RoundedRectangle(cornerRadius: Meadow.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Meadow.cardRadius, style: .continuous)
            .stroke(Meadow.border, lineWidth: 1))
    }
}

/// Brand takeover while the account is created, so the wait reads as intention.
struct OnboardingCreatingView: View {
    @State private var pulse = false

    var body: some View {
        ZStack {
            Meadow.accent.ignoresSafeArea()

            VStack(spacing: 22) {
                MeadowMark(height: 62, tint: Meadow.onAccent)
                    .scaleEffect(pulse ? 1.04 : 0.96)
                    .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
                Text("Planting your garden…")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Meadow.onAccent)
            }
        }
        .onAppear { pulse = true }
    }
}
