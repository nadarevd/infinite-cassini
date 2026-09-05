import SwiftUI

/// The frame every signup screen shares: the mark, one question, the content
/// that answers it, and the way forward.
///
/// There used to be two of these — one for the credentials step, one for
/// everything after it — and they disagreed about nearly everything: a 34pt
/// headline against a 38pt one, a green progress bar against a row of ink
/// rules, a circular arrow button against a full-width dark one. Walking the
/// funnel meant watching the app change its mind twice.
///
/// Progress is `MeadowStepper`, the same component the tour uses. The funnel is
/// the second half of one journey, so it counts the same way and sits in the
/// same place: above the button, under the thumb.
struct OnboardingScaffold<Content: View>: View {
    /// Nil for screens that are not part of the funnel — signing in is a way
    /// out of it, not a step through it, so it shows no progress.
    var step: OnboardingStep?
    var title: String
    var subtitle: String?
    var continueLabel: String
    var canContinue: Bool = true
    var isBusy: Bool = false
    var footnote: String?
    var errorMessage: String?
    var continueIdentifier: String = "signup.continue"
    /// A quieter way on, for steps that can be answered by declining.
    var secondaryLabel: String?
    var onSecondary: (() -> Void)?
    /// Nil hides the back control.
    var onBack: (() -> Void)?
    var onContinue: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    question
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Meadow.margin)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)

            footer
        }
        .background(Meadow.paper.ignoresSafeArea())
    }

    private var header: some View {
        ZStack {
            MeadowMark(height: 26)
            HStack {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "arrow.left")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Meadow.ink)
                            .frame(width: 44, height: 44)
                            .background(Meadow.surface, in: Circle())
                            .overlay(Circle().strokeBorder(Meadow.border, lineWidth: 1))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("signup.back")
                }
                Spacer()
            }
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.top, 6)
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(Meadow.headline(30))
                .tracking(Meadow.tracking(forSize: 30))
                .foregroundStyle(Meadow.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let subtitle {
                Text(subtitle)
                    .font(Meadow.subhead)
                    .foregroundStyle(Meadow.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("signup.error")
            }

            if let footnote {
                Text(footnote)
                    .font(.footnote)
                    .foregroundStyle(Meadow.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let step {
                MeadowStepper(count: OnboardingStep.order.count, index: step.index, onSelect: nil)
                    .padding(.vertical, 4)
            }

            MeadowPrimaryButton(title: continueLabel, isEnabled: canContinue,
                                isBusy: isBusy, action: onContinue)
                .accessibilityIdentifier(continueIdentifier)

            if let secondaryLabel, let onSecondary {
                Button(secondaryLabel, action: onSecondary)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .buttonStyle(.pressable)
                    .disabled(isBusy)
                    .accessibilityIdentifier("signup.secondary")
            }
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.top, 10)
        .padding(.bottom, 10)
    }
}

/// The Meadow mark. Uses the supplied vector where present, and degrades to
/// type so no screen depends on an asset having been dropped in.
struct MeadowMark: View {
    var height: CGFloat = 28
    /// The lockup carrying the "+" — paid-tier surfaces only.
    var plus: Bool = false
    /// The supplied mark is a white-filled vector, which disappears on paper.
    /// Drawing it as a template lets each surface tint it correctly; `ink`
    /// adapts on its own, so light and dark both work without a second asset.
    var tint: Color = Meadow.ink

    var body: some View {
        Group {
            if plus, let logo = UIImage(named: "MeadowLogoPlus") {
                // The "+" lockup ships with its own gradient — leave it alone.
                Image(uiImage: logo).resizable().scaledToFit()
            } else if let glyph = UIImage(named: "MeadowGlyph") {
                // The real mark: note *and* leaf. MeadowLogoIcon is the note
                // on its own, which reads as a generic music glyph.
                Image(uiImage: glyph.withRenderingMode(.alwaysTemplate))
                    .resizable().scaledToFit()
                    .foregroundStyle(tint)
            } else if let icon = UIImage(named: "MeadowLogoIcon") {
                Image(uiImage: icon.withRenderingMode(.alwaysTemplate))
                    .resizable().scaledToFit()
                    .foregroundStyle(tint)
            } else {
                Text("Meadow")
                    .font(.system(size: height, weight: .bold))
                    .foregroundStyle(tint)
            }
        }
        .frame(height: height)
        .accessibilityLabel(plus ? "Meadow Plus" : "Meadow")
    }
}
