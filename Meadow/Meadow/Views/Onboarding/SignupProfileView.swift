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
            if !handleEdited {
                handle = SignupIdentity.suggestedHandle(from: displayName)
                // A suggestion still has to be checked: the commonest name
                // makes the commonest handle, and the second person to type it
                // must find out here rather than at the end.
                availability?.check(handle)
            }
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
    private var previewName: String {
        SignupIdentity.cleanName(displayName).isEmpty ? "Your name here" : SignupIdentity.cleanName(displayName)
    }

    var body: some View {
        OnboardingScaffold(
            step: .profile,
            title: OnboardingStep.profile.title,
            subtitle: OnboardingStep.profile.subtitle,
            continueLabel: OnboardingStep.profile.continueLabel,
            canContinue: isValid,
            footnote: "Photos are optional. You can change any of this later.",
            errorMessage: importError,
            onBack: onBack,
            onContinue: submit
        ) {
            header
            fields
            MeadowReassurance(text: "Your name and handle are public on your profile and the seeds you plant.",
                              symbol: "person.crop.circle")
        }
        .meadowKeyboardBar(focus: $focusedField, order: [.name, .handle])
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
                    avatar.offset(x: 20, y: Self.avatarSize / 2)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(previewName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Meadow.ink)
                    .lineLimit(1)
                Text(handle.isEmpty ? "@yourname" : "@\(handle)")
                    .font(.subheadline)
                    .foregroundStyle(Meadow.accent)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Self.avatarSize / 2 + 10)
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
                    Label("Add a banner", systemImage: "photo")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .shadow(color: .black.opacity(0.4), radius: 6, y: 2)
                }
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
                    Image(systemName: avatarImage == nil ? "plus" : "pencil")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Meadow.onAccent)
                        .frame(width: 28, height: 28)
                        .background(Meadow.accent, in: Circle())
                        .overlay(Circle().strokeBorder(Meadow.paper, lineWidth: 2))
                        .offset(x: 2, y: 2)
                }
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(avatarImage == nil ? "Add a profile photo" : "Change your profile photo")
    }

    // MARK: - Fields

    private var fields: some View {
        VStack(alignment: .leading, spacing: 18) {
            input(label: "Display name", isFocused: focusedField == .name,
                  activate: { focusedField = .name }) {
                TextField("What should we call you?", text: nameBinding)
                    .textContentType(.nickname)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.next)
                    .focused($focusedField, equals: .name)
                    .onSubmit { focusedField = .handle }
                    .accessibilityLabel("Display name")
                    .accessibilityIdentifier("signup.name")
            }

            input(label: "Handle", isFocused: focusedField == .handle,
                  activate: { focusedField = .handle }) {
                HStack(spacing: 4) {
                    Text("@").foregroundStyle(Meadow.inkSecondary)
                    TextField("yourname", text: handleBinding)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.continue)
                        .focused($focusedField, equals: .handle)
                        .onSubmit(submit)
                        .accessibilityLabel("Handle")
                        .accessibilityHint("3 to 20 letters, numbers, or underscores")
                        .accessibilityIdentifier("signup.handle")
                    Text("\(handle.count)/\(SignupIdentity.handleLimit)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Meadow.inkSecondary)
                        .accessibilityHidden(true)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HandleStatusLabel(state: availability?.state ?? .empty, handle: handle)

                if handleEdited, !SignupIdentity.suggestedHandle(from: displayName).isEmpty,
                   handle != SignupIdentity.suggestedHandle(from: displayName) {
                    Button {
                        handleEdited = false
                        handle = SignupIdentity.suggestedHandle(from: displayName)
                    } label: {
                        Text("Use @\(SignupIdentity.suggestedHandle(from: displayName))")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Meadow.accent)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func input<Content: View>(label: String, isFocused: Bool,
                                      activate: @escaping () -> Void,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(label).font(.subheadline.weight(.semibold))
            content()
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .background(Meadow.field, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(isFocused ? Meadow.accent : Meadow.border,
                                  lineWidth: isFocused ? 1.5 : 1))
                // The box is the target, not just the glyphs inside it.
                .contentShape(.rect)
                .onTapGesture(perform: activate)
        }
        .foregroundStyle(Meadow.ink)
        .tint(Meadow.accent)
    }


    // MARK: - Actions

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
        displayName = SignupIdentity.cleanName(displayName)
        focusedField = nil
        onContinue()
    }
}
