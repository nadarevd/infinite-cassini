#if DEBUG
import PhotosUI
import SwiftUI

/// Beat 6 above the caption: the privacy line and "Move the pin", or the
/// waiting seed when location was refused.
struct OnboardingV3PlantPanel: View {
    var planting: OnboardingV3Planting
    var track: MusicTrack?
    var onMovePin: () -> Void
    var onPinPlaced: () -> Void

    var body: some View {
        Group {
            if planting.isWaiting(track: track) && planting.location != .unasked {
                note(track == nil
                     ? "Your seed is ready for a song. Plant it from the map when you've picked one."
                     : "Your seed is ready. Plant it when you allow location.", systemImage: "leaf")
            } else if planting.isMovingPin {
                HStack {
                    Text("Drag the map to place your seed.").font(.subheadline)
                    Spacer()
                    Button("Done", action: onPinPlaced).font(.subheadline.weight(.semibold))
                        .foregroundStyle(Meadow.link)
                }
                .padding(Meadow.Space.m)
                .glassEffect(.regular, in: .capsule)
            } else if planting.location == .located && !planting.isPlanted {
                HStack(spacing: Meadow.Space.s) {
                    Image(systemName: "hand.raised").foregroundStyle(Meadow.inkSecondary)
                    Text("You're planting here. Prefer somewhere else?").font(.footnote)
                    Button("Move the pin", action: onMovePin).font(.footnote.weight(.semibold))
                        .foregroundStyle(Meadow.link)
                }
                .padding(Meadow.Space.m)
                .glassEffect(.regular, in: .capsule)
            }
        }
        .padding(.horizontal, Meadow.margin)
    }

    private func note(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.footnote)
            .padding(Meadow.Space.m)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }
}

/// Beat 7: the account, as a full screen over the softened map. Apple first;
/// email as a smaller
/// link; then name, handle (checked with the server as typed), an optional
/// photo, 13+, terms, and one collapsed row for where they heard of Meadow
/// and an invite code. Coming from "Continue with Apple" it is only the name,
/// the handle and 13+.
struct OnboardingV3AccountPanel<Seed: View>: View {
    @Bindable var session: OnboardingV3Session
    var hasAccount: Bool
    var onApple: () -> Void
    @ViewBuilder var seed: () -> Seed

    @Environment(AppModel.self) private var model
    @State private var photo: PhotosPickerItem?
    @State private var showsHeard = false
    private enum Field { case email, password, name, handle }
    @FocusState private var focus: Field?

    var body: some View {
        let fields = session.form(hasAccount: hasAccount).fields
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: Meadow.Space.l) {
                HStack(spacing: Meadow.Space.m) {
                    seed()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(OnboardingV3Step.account.headline).font(.title2.weight(.bold))
                        Text(OnboardingV3Step.account.subline).font(.subheadline)
                            .foregroundStyle(Meadow.inkSecondary)
                    }
                }
                if fields.contains(.apple) {
                    AppleSignInButton(onFinished: onApple, adaptsToScheme: true)
                    // The terms checkbox below is for email; Apple goes
                    // straight through, so the agreement is stated here.
                    Text(TermsAgreement.text(prefix: "By continuing with Apple, you agree to the"))
                        .font(.caption)
                        .foregroundStyle(Meadow.inkSecondary)
                        .tint(Meadow.link)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Use email instead") { withAnimation { session.draft.usesEmail = true } }
                        .font(.footnote.weight(.semibold)).foregroundStyle(Meadow.link)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                if fields.contains(.email) { credentials }
                identity(showsPhoto: fields.contains(.photo))
                SignupAgeCheck(isConfirmed: $session.draft.confirmedAge)
                if fields.contains(.terms) { SignupConsent(isAccepted: $session.draft.acceptedTerms) }
                if fields.contains(.heard) { heard }
            }
            .padding(.horizontal, Meadow.margin)
            .padding(.vertical, Meadow.Space.l)
        }
        // The focused field is scrolled to the middle of what is left above
        // the keyboard, so on a small phone it is never under it.
        .onChange(of: focus) { _, field in
            guard let field else { return }
            withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(field, anchor: .center) }
        }
        }
        .scrollDismissesKeyboard(.interactively)
        // iOS's inset text field radius, not Meadow's softer card fields.
        .environment(\.meadowFieldCorner, 12)
        .onAppear { session.prepareAccount(model, hasAccount: hasAccount) }
        .onChange(of: hasAccount) { session.prepareAccount(model, hasAccount: hasAccount) }
        .task(id: photo) { await importPhoto() }
    }

    private var credentials: some View {
        VStack(spacing: Meadow.Space.s) {
            MeadowField(label: "Email", hasText: !session.draft.email.isEmpty, isFocused: focus == .email,
                        onActivate: { focus = .email }) {
                TextField(String(), text: $session.draft.email, prompt: Text(verbatim: "you@example.com"))
                    .focused($focus, equals: .email)
                    .textContentType(.emailAddress).keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .submitLabel(.next).onSubmit { focus = .password }
            }
            .id(Field.email)
            MeadowField(label: "Password", helper: "At least 8 characters.",
                        hasText: !session.draft.password.isEmpty, isFocused: focus == .password,
                        onActivate: { focus = .password }) {
                SecureField("At least 8 characters", text: $session.draft.password)
                    .focused($focus, equals: .password).textContentType(.newPassword)
                    .submitLabel(.next).onSubmit { focus = .name }
            }
            .id(Field.password)
        }
    }

    private func identity(showsPhoto: Bool) -> some View {
        // Read on the main actor: the picker's label closure is Sendable.
        let name = session.draft.name, avatar = session.draft.avatar
        return HStack(alignment: .top, spacing: Meadow.Space.m) {
            if showsPhoto {
                PhotosPicker(selection: $photo, matching: .images) {
                    SignupPortrait(name: name, image: avatar, size: 56)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "camera.fill").font(.caption2.weight(.bold))
                                .padding(5).background(Meadow.raised, in: Circle())
                        }
                }
                .accessibilityLabel(avatar == nil ? "Add a profile photo, optional" : "Change your photo")
            }
            VStack(alignment: .leading, spacing: Meadow.Space.s) {
                MeadowField(label: "Name", hasText: !session.draft.name.isEmpty, isFocused: focus == .name,
                            onActivate: { focus = .name }) {
                    TextField("Your name", text: $session.draft.name)
                        .focused($focus, equals: .name).textContentType(.name)
                        .submitLabel(.next).onSubmit { focus = .handle }
                        .onChange(of: session.draft.name) { session.nameChanged() }
                }
                .id(Field.name)
                MeadowField(label: "Handle", hasText: !session.draft.handle.isEmpty, isFocused: focus == .handle,
                            onActivate: { focus = .handle }) {
                    TextField("handle", text: Binding(get: { session.draft.handle }, set: { value in
                        session.draft.handle = value
                        session.handleChanged()
                    }))
                    .focused($focus, equals: .handle)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .submitLabel(.done).onSubmit { focus = nil }
                }
                .id(Field.handle)
                if let availability = session.availability {
                    HandleStatusLabel(state: availability.state, handle: session.draft.handle)
                }
            }
        }
    }

    private var heard: some View {
        DisclosureGroup(isExpanded: $showsHeard) {
            SignupHeardFields(attribution: $session.draft.attribution)
            .padding(.top, Meadow.Space.s)
        } label: {
            Text("How did you hear about Meadow? · Invite code").font(.subheadline)
        }
        .tint(Meadow.ink)
    }

    private func importPhoto() async {
        guard let photo else { return }
        defer { self.photo = nil }
        do {
            session.draft.avatar = try await SignupPhotoImport.load(photo)
        } catch is CancellationError {
        } catch {
            session.failure = "Couldn't open that photo. Try another one."
        }
    }
}

/// Beat 9 above the caption: the first quest, from the real board, and
/// Meadow+'s promise in its exact words (marketing facts F25).
struct OnboardingV3LandPanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: Meadow.Space.m) {
            if let board = model.quests.board,
               let quest = board.quests.first(where: { $0.state == .inProgress }) ?? board.quests.first {
                QuestRow(quest: board.offering(quest), newcomer: true, grantsRewards: board.grantsRewards,
                         isClaiming: false, onClaim: {})
                    .padding(Meadow.Space.m)
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
            }
            Text("Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(Meadow.inkSecondary)
        }
        .padding(.horizontal, Meadow.margin)
        .onAppear { model.refreshQuests() }
    }
}
#endif
