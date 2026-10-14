import SwiftUI

/// "How did you hear about Meadow?", and a friend's invite code.
///
/// Both optional and both one screen: a tap on a chip is the whole answer,
/// and the way on before anything is chosen is the quiet skip, as on the song
/// step. The code is typed rather than read from the clipboard or the link:
/// the beta reaches people through TestFlight, which drops the link's query,
/// and reading the clipboard uninvited is a privacy prompt for one field.
///
/// Chips, not the catalog step's rows: ten short answers as rows would be a
/// long scroll for a question somebody may not want to answer at all. Built
/// from the same tokens; a Figma pass is still owed (see the 0.3.1 log).
struct SignupHeardView: View {
    @Binding var attribution: SignupAttribution
    let onBack: () -> Void
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private enum Field { case detail, code }
    @FocusState private var focus: Field?

    private var codeIsMalformed: Bool {
        let typed = attribution.inviteCode.trimmingCharacters(in: .whitespaces)
        return !typed.isEmpty && SignupAttribution.normalizedCode(typed) == nil
    }

    var body: some View {
        OnboardingScaffold(
            step: .heard,
            title: OnboardingStep.heard.title,
            subtitle: OnboardingStep.heard.subtitle,
            continueLabel: attribution.isEmpty ? nil : OnboardingStep.heard.continueLabel,
            canContinue: !codeIsMalformed,
            secondaryLabel: attribution.isEmpty ? "Skip" : nil,
            onSecondary: onContinue,
            onBack: onBack,
            onContinue: onContinue
        ) {
            FlowLayout(spacing: Meadow.Space.s, lineSpacing: Meadow.Space.s) {
                ForEach(HeardFrom.allCases) { choice in chip(choice) }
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
                        helper: codeIsMalformed ? "Invite codes are 8 letters and numbers."
                                                : "Got one from a friend? Optional.",
                        status: codeIsMalformed && focus != .code ? .error : .neutral,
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

    private func chip(_ choice: HeardFrom) -> some View {
        let selected = attribution.heardFrom == choice
        return Button {
            withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.22)) {
                // A second tap takes the answer back, so a mis-tap never forces one.
                attribution.heardFrom = selected ? nil : choice
            }
            if attribution.heardFrom == .other { focus = .detail }
        } label: {
            Text(choice.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Meadow.onBrand : Meadow.ink)
                .padding(.horizontal, Meadow.Space.l)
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
