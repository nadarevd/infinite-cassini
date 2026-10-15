import SwiftUI

/// "How did you hear about Meadow?", and a friend's invite code.
///
/// Both optional and both one screen: a tap on a chip is the whole answer,
/// and the way on before anything is chosen is the quiet skip, as on the song
/// step. The code is typed rather than read from the clipboard or the link:
/// the beta reaches people through TestFlight, which drops the link's query,
/// and reading the clipboard uninvited is a privacy prompt for one field.
///
/// Chips, not the catalog step's rows: nine short answers as rows would be a
/// long scroll for a question somebody may not want to answer at all. Figma
/// `Meadow/Onboarding` row y=4800 (510:19637–510:20765), chip 510:1224.
///
/// A well-formed code gets "Looks right." The check is the format only and
/// never asks the server: saying whether a code exists would let anyone
/// enumerate them.
struct SignupHeardView: View {
    @Binding var attribution: SignupAttribution
    let onBack: () -> Void
    let onContinue: () -> Void

    var body: some View {
        OnboardingScaffold(
            step: .heard,
            title: OnboardingStep.heard.title,
            subtitle: OnboardingStep.heard.subtitle,
            continueLabel: attribution.isEmpty ? nil : OnboardingStep.heard.continueLabel,
            canContinue: attribution.codeFormat != .malformed,
            secondaryLabel: attribution.isEmpty ? "Skip" : nil,
            onSecondary: onContinue,
            onBack: onBack,
            onContinue: onContinue
        ) {
            SignupHeardFields(attribution: $attribution)
        }
    }
}

/// The question's chips, the "Where?" field for Other, and the invite code.
/// Shared by the sign-up step and onboarding v3's collapsed row.
struct SignupHeardFields: View {
    @Binding var attribution: SignupAttribution

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private enum Field { case detail, code }
    @FocusState private var focus: Field?

    private var codeFormat: SignupAttribution.CodeFormat { attribution.codeFormat }

    var body: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.l) {
            FlowLayout(spacing: Meadow.Space.s, lineSpacing: Meadow.Space.s) {
                ForEach(HeardFrom.choices) { choice in chip(choice) }
            }

            if attribution.heardFrom == .other {
                MeadowField(label: "Where?", accessory: .count(attribution.detail.count,
                                                             limit: SignupAttribution.detailLimit),
                            hasText: !attribution.detail.isEmpty, isFocused: focus == .detail,
                            onActivate: { focus = .detail }) {
                    TextField("A poster, a podcast…", text: $attribution.detail)
                        .focused($focus, equals: .detail)
                        .submitLabel(.next)
                        .onSubmit { focus = .code }
                        .onChange(of: attribution.detail) { _, new in
                            if new.count > SignupAttribution.detailLimit {
                                attribution.detail = String(new.prefix(SignupAttribution.detailLimit))
                            }
                        }
                        .accessibilityIdentifier("signup.heard.detail")
                }
                .transition(.opacity)
            }

            MeadowField(label: "Invite code",
                        helper: codeHelper,
                        status: codeStatus,
                        accessory: .clear { attribution.inviteCode = "" },
                        hasText: !attribution.inviteCode.isEmpty, isFocused: focus == .code,
                        onActivate: { focus = .code }) {
                TextField(String(), text: $attribution.inviteCode, prompt: Text(verbatim: "ABCD1234"))
                    .focused($focus, equals: .code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit { focus = nil }
                    .accessibilityLabel("Invite code, optional")
                    .accessibilityIdentifier("signup.heard.code")
            }
        }
    }

    private var codeHelper: String {
        switch codeFormat {
        case .malformed: return "Invite codes are 8 letters and numbers."
        case .wellFormed: return "Looks right."
        case .empty: return "Got one from a friend? Optional."
        }
    }

    private var codeStatus: MeadowFieldStatus {
        switch codeFormat {
        case .wellFormed: return .valid
        // Not while typing: half a code is not a mistake yet.
        case .malformed: return focus == .code ? .neutral : .error
        case .empty: return .neutral
        }
    }

    private func chip(_ choice: HeardFrom) -> some View {
        let selected = attribution.heardFrom == choice
        return Button {
            withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.22)) {
                // A second tap takes the answer back, so a mis-tap never forces one.
                attribution.heardFrom = selected ? nil : choice
            }
            switch attribution.heardFrom {
            case .other:  focus = .detail
            // A friend usually means a code: put the cursor where it goes.
            case .friend: focus = .code
            default:      break
            }
        } label: {
            Text(choice.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Meadow.onBrand : Meadow.ink)
                // Figma Choice Chip: 20pt sides, 44pt tall.
                .padding(.horizontal, 20)
                .frame(minHeight: 44)
                .background(selected ? AnyShapeStyle(Meadow.accent) : AnyShapeStyle(Color(.tertiarySystemFill)),
                            in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier("signup.heard.\(choice.rawValue)")
    }
}
