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
        HStack(alignment: .top, spacing: Meadow.Space.xs) {
            Button {
                isAccepted.toggle()
            } label: {
                ZStack {
                    Circle()
                        .fill(isAccepted ? Meadow.accent : .clear)
                    Circle()
                        .strokeBorder(isAccepted ? .clear : Meadow.inkSecondary, lineWidth: 1.5)
                    if isAccepted {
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
            .animation(Meadow.Motion.enter(0.18), value: isAccepted)
            .accessibilityLabel("I agree to the Terms and Privacy Policy")
            .accessibilityAddTraits(isAccepted ? [.isSelected, .isButton] : .isButton)
            .accessibilityIdentifier("signup.consent")

            Text(Self.copy)
                .font(.footnote)
                .foregroundStyle(Meadow.inkSecondary)
                .tint(Meadow.accent)
                .fixedSize(horizontal: false, vertical: true)
                // Centres the first line on the circle.
                .padding(.top, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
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
