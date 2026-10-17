import SwiftUI
import PhotosUI

/// Name, handle, avatar and banner — one screen, because they are one thing.
///
/// A banner with an avatar overlapping it is a profile header, and every app on
/// the phone edits it as a single unit. Splitting it across screens was the
/// crowded option, not the merged one: this way the preview at the top *is* the
/// two controls, so there is nothing here that only exists to explain itself.
struct SignupProfileView: View {
    @Binding var displayName: String
    @Binding var handle: String
    @Binding var handleEdited: Bool
    @Binding var avatarImage: UIImage?
    @Binding var bannerImage: UIImage?
    /// "I'm 13 or older", for an account that skipped the account step
    /// (Apple). Nil when it was already answered.
    var ageConfirmation: Binding<Bool>?
    let onBack: () -> Void
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focusedField: Field?
    /// Which slot the picker is filling. Kept separate from whether it is
    /// showing: dismissing the picker used to clear this, and it cleared before
    /// the import task read it, so every chosen photo was silently dropped.
    @State private var slot: Slot = .avatar
    @State private var isPicking = false
    @State private var selection: PhotosPickerItem?
    @State private var cropping: Crop?
    @State private var isImporting = false
    @State private var importError: String?
    @State private var didSubmit = false

    private enum Field { case name, handle }

    @Environment(AppModel.self) private var model
    @State private var availability: HandleAvailability?
    private enum Slot: Identifiable { case avatar, banner; var id: Self { self } }
    private struct Crop: Identifiable {
        let id = UUID()
        let image: UIImage
        let slot: Slot
    }

    private var nameBinding: Binding<String> {
        Binding(get: { displayName }, set: { value in
            displayName = String(value.prefix(SignupIdentity.nameLimit))
            if !handleEdited { suggestHandle() }
        })
    }

    private var handleBinding: Binding<String> {
        Binding(get: { handle }, set: { value in
            // Only a user edit claims ownership, never a generated suggestion.
            handleEdited = true
            handle = SignupIdentity.normalizedHandle(value)
            availability?.check(handle)
        })
    }

    /// Format *and* availability. Letting somebody past this screen with a
    /// taken handle is what produced an account named after their email
    /// address — the write failed silently and the server's fallback stood.
    private var isValid: Bool {
        SignupIdentity.isValid(name: displayName, handle: handle) && (availability?.state ?? .empty).allowsSubmit
    }

    var body: some View {
        OnboardingScaffold(
            step: .profile,
            title: OnboardingStep.profile.title,
            subtitle: OnboardingStep.profile.subtitle,
            continueLabel: OnboardingStep.profile.continueLabel,
            canContinue: isValid && ageConfirmation?.wrappedValue != false,
            errorMessage: importError,
            onBack: onBack,
            onContinue: submit
        ) {
            header
            fields
            if let ageConfirmation {
                SignupAgeCheck(isConfirmed: ageConfirmation)
            }
        }
        .onAppear {
            guard availability == nil else { return }
            let checker = HandleAvailability(backend: model.backend)
            availability = checker
            // Re-checks whatever is already typed when coming back to this
            // screen, so a handle that was free five minutes ago is not still
            // showing as free after somebody else took it.
            checker.check(handle)
        }
        .photosPicker(isPresented: $isPicking, selection: $selection, matching: .images)
        .task(id: selection) {
            guard let selection else { return }
            await importPhoto(selection, into: slot)
        }
        .sheet(item: $cropping) { candidate in
            ImageCropperView(
                image: candidate.image,
                aspectRatio: candidate.slot == .avatar ? 1 : SignupProfileView.bannerAspect,
                title: candidate.slot == .avatar ? "Make it yours" : "Set your banner",
                isCircular: candidate.slot == .avatar,
                onCancel: { cropping = nil },
                onConfirm: { image in
                    switch candidate.slot {
                    case .avatar: avatarImage = image
                    case .banner: bannerImage = image
                    }
                    cropping = nil
                })
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: focusedField)
    }

    // MARK: - Header

    /// The crop keeps the app's 2:1 so what is stored matches what the profile
    /// will show. The *preview* is capped shorter than that: at full width 2:1
    /// is 180pt, which with the avatar and the name below it pushed both fields
    /// off the bottom of the screen — the crowding this merge risked.
    private static var bannerAspect: CGFloat { Theme.bannerAspectRatio }
    private static let bannerHeight: CGFloat = 124
    private static let avatarSize: CGFloat = 76

    /// The preview is the control. Tapping the banner or the avatar picks it —
    /// there are no separate "choose a photo" buttons, because the thing you
    /// want to change is right there and already looks like itself.
    private var header: some View {
        VStack(spacing: 0) {
            banner
                .overlay(alignment: .bottomLeading) {
                    avatar.offset(x: Meadow.Space.l, y: Self.avatarSize / 2)
                }

            // Said once, beside the photos it is about, instead of as a
            // footnote under the button where it crowded the progress dots.
            Text("Photos are optional.")
                .font(.footnote)
                .foregroundStyle(Meadow.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, Meadow.Space.l + Self.avatarSize + Meadow.Space.m)
                .padding(.top, Meadow.Space.s)
                .frame(minHeight: Self.avatarSize / 2 + Meadow.Space.s, alignment: .top)
        }
        .accessibilityElement(children: .contain)
    }

    private var banner: some View {
        Button { pick(.banner) } label: {
            ZStack {
                if let bannerImage {
                    Image(uiImage: bannerImage).resizable().scaledToFill()
                } else {
                    Theme.profilePlaceholder
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Text(bannerImage == nil ? "Add banner" : "Change banner")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, Meadow.Space.m)
                    .frame(minHeight: 32)
                    .background(.black.opacity(0.35), in: Capsule())
                    .padding(Meadow.Space.m)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.bannerHeight)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(bannerImage == nil ? "Add a banner photo" : "Change your banner photo")
    }

    private var avatar: some View {
        Button { pick(.avatar) } label: {
            SignupPortrait(name: displayName, image: avatarImage, size: Self.avatarSize)
                .overlay(Circle().strokeBorder(Meadow.paper, lineWidth: 3.5))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "camera.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Meadow.ink)
                        .frame(width: 28, height: 28)
                        .background(Meadow.raised, in: Circle())
                        .overlay(Circle().strokeBorder(Meadow.paper, lineWidth: 2))
                        .offset(x: 2, y: 2)
                }
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(avatarImage == nil ? "Add a profile photo" : "Change your profile photo")
    }

    // MARK: - Fields

    private var fields: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.l) {
            MeadowField(label: "Display name",
                        helper: nameNeedsAttention ? "Add the name people will see." : nil,
                        status: nameNeedsAttention ? .error : .neutral,
                        accessory: .clear { nameBinding.wrappedValue = "" },
                        hasText: !displayName.isEmpty,
                        isFocused: focusedField == .name,
                        onActivate: { focusedField = .name }) {
                TextField("What should we call you?", text: nameBinding)
                    .textContentType(.nickname)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.next)
                    .focused($focusedField, equals: .name)
                    .onSubmit { focusedField = .handle }
                    .accessibilityLabel("Display name")
                    .accessibilityIdentifier("signup.name")
            }

            VStack(alignment: .leading, spacing: 0) {
                MeadowField(label: "Handle", helper: handleHelper.text, status: handleHelper.status,
                            prefix: "@", accessory: handleAccessory, hasText: !handle.isEmpty,
                            isFocused: focusedField == .handle,
                            onActivate: { focusedField = .handle }) {
                    TextField("yourname", text: handleBinding)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.continue)
                        .focused($focusedField, equals: .handle)
                        .onSubmit(submit)
                        .accessibilityLabel("Handle")
                        .accessibilityHint("3 to 20 letters, numbers, or underscores")
                        .accessibilityIdentifier("signup.handle")
                }

                if handleEdited, !SignupIdentity.suggestedHandle(from: displayName).isEmpty,
                   handle != SignupIdentity.suggestedHandle(from: displayName) {
                    Button {
                        handleEdited = false
                        suggestHandle()
                    } label: {
                        // Not "Use @name": the plain name may be taken, and
                        // the suggester then offers a numbered one instead.
                        Text("Suggest one from my name")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Meadow.accent)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Only after a submit attempt: an empty name is the starting state, not
    /// a mistake.
    private var nameNeedsAttention: Bool {
        didSubmit && SignupIdentity.cleanName(displayName).isEmpty
    }

    /// The server's answer, at the end of the box where the eye already is,
    /// and in words on the line under it.
    private var handleAccessory: MeadowFieldAccessory {
        switch availability?.state ?? .empty {
        case .checking:          return .checking
        case .available:         return .available
        case .taken, .invalid:   return .error
        case .empty:             return .count(handle.count, limit: SignupIdentity.handleLimit)
        }
    }

    private var handleHelper: (text: String, status: MeadowFieldStatus) {
        switch availability?.state ?? .empty {
        case .empty:
            return ("Letters, numbers and underscores. 3–\(SignupIdentity.handleLimit) characters.", .neutral)
        case .invalid(let reason):
            return (reason, .error)
        case .checking:
            return ("Checking…", .neutral)
        case .available:
            return ("@\(handle) is yours.", .valid)
        case .taken:
            return ("@\(handle) is taken. Try another.", .error)
        }
    }

    // MARK: - Actions

    /// A suggestion still has to be checked: the commonest name makes the
    /// commonest handle, and the second person to type it must be offered a
    /// free one rather than told their own suggestion is taken. The suggester
    /// only offers what the server confirmed, falling back to added digits.
    private func suggestHandle() {
        availability?.suggest(from: displayName) { suggestion in
            // Typing in the handle box while the server was being asked means
            // the person has chosen; a late suggestion must not overwrite it.
            guard !handleEdited else { return }
            handle = suggestion
        }
    }

    private func pick(_ slot: Slot) {
        self.slot = slot
        isPicking = true
    }

    @MainActor
    private func importPhoto(_ item: PhotosPickerItem, into slot: Slot) async {
        isImporting = true
        importError = nil
        defer {
            isImporting = false
            selection = nil // The same photo can be chosen again after cancel.
        }
        do {
            cropping = Crop(image: try await SignupPhotoImport.load(item), slot: slot)
        } catch is CancellationError {
            // Navigating away cancels the import, not the photo already chosen.
        } catch {
            importError = "Couldn't open that photo. Try another one."
        }
    }

    private func submit() {
        didSubmit = true
        guard isValid else {
            focusedField = SignupIdentity.cleanName(displayName).isEmpty ? .name : .handle
            return
        }
        guard ageConfirmation?.wrappedValue != false else { focusedField = nil; return }
        displayName = SignupIdentity.cleanName(displayName)
        focusedField = nil
        onContinue()
    }
}
