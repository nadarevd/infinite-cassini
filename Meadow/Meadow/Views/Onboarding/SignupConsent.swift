import SwiftUI

/// The terms checkbox on the account step.
///
/// Guideline 1.2: an app with user content must have people accept terms that
/// forbid objectionable content before they can post any. The rule is named in
/// the sentence itself rather than left behind the link, because the review
/// note asks for the agreement to be to *that*, not to a document.
///
/// The circle is the target, padded to 44pt; the sentence is not, so tapping
/// "Terms" opens the terms instead of ticking the box.
struct SignupConsent: View {
    @Binding var isAccepted: Bool

    var body: some View {
        SignupCheck(isOn: $isAccepted,
                    accessibilityLabel: "I agree to the Terms and Privacy Policy",
                    identifier: "signup.consent") {
            Text(Self.copy)
        }
    }

    /// Built as an `AttributedString` because `Text` does not parse a markdown
    /// link whose URL arrives through string interpolation.
    static var copy: AttributedString {
        let markdown = "I agree to the [Terms](\(APIConfig.webURL)/terms) and "
            + "[Privacy Policy](\(APIConfig.webURL)/privacy), including Meadow's rules "
            + "on abuse and objectionable content."
        return (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}

/// "I'm 13 or older", on the account step beside the terms.
///
/// The terms already say Meadow is for people 13 and up; this asks once,
/// plainly, rather than for a birth date nobody needs to keep. A tick is the
/// whole answer, and when it was given is kept by `AgeConfirmation`.
struct SignupAgeCheck: View {
    @Binding var isConfirmed: Bool

    var body: some View {
        SignupCheck(isOn: $isConfirmed,
                    accessibilityLabel: "I'm 13 or older",
                    identifier: "signup.age") {
            Text("I'm 13 or older.")
        }
    }
}

/// The round tick the account step's confirmations share. The circle is the
/// target, padded to 44pt; the sentence is not, so a link in it opens.
struct SignupCheck<Label: View>: View {
    @Binding var isOn: Bool
    let accessibilityLabel: String
    let identifier: String
    @ViewBuilder var label: () -> Label

    var body: some View {
        HStack(alignment: .top, spacing: Meadow.Space.xs) {
            Button {
                isOn.toggle()
            } label: {
                ZStack {
                    Circle()
                        .fill(isOn ? Meadow.accent : .clear)
                    Circle()
                        .strokeBorder(isOn ? .clear : Meadow.inkSecondary, lineWidth: 1.5)
                    if isOn {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Meadow.onBrand)
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .frame(width: 22, height: 22)
                .frame(width: 36, height: 44, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .animation(Meadow.Motion.enter(0.18), value: isOn)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            .accessibilityIdentifier(identifier)

            label()
                .font(.footnote)
                .foregroundStyle(Meadow.inkSecondary)
                .tint(Meadow.accent)
                .fixedSize(horizontal: false, vertical: true)
                // Centres the first line on the circle.
                .padding(.top, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
