import SwiftUI

/// The frame every signup screen shares: a nav bar, one question, the content
/// that answers it, and the way forward.
///
/// There used to be two of these — one for the credentials step, one for
/// everything after it — and they disagreed about nearly everything: a 34pt
/// headline against a 38pt one, a green progress bar against a row of ink
/// rules, a circular arrow button against a full-width dark one. Walking the
/// funnel meant watching the app change its mind twice.
///
/// Progress is `MeadowStepProgress`, in the nav bar beside the back button.
/// It used to sit above the button with a footnote over it, and the three
/// crowded the one strip of screen the thumb is meant to find quickly. Notes
/// that belong to a step now sit with that step's content instead.
struct OnboardingScaffold<Content: View, Footer: View>: View {
    /// Nil for screens that are not part of the funnel — signing in is a way
    /// out of it, not a step through it, so it shows no progress.
    var step: OnboardingStep?
    var title: String
    var subtitle: String?
    /// Nil leaves the screen without a primary button, for a step whose way
    /// forward is choosing something in its content.
    var continueLabel: String?
    var canContinue: Bool = true
    var isBusy: Bool = false
    var errorMessage: String?
    var continueIdentifier: String = "signup.continue"
    /// A quieter way on, for steps that can be answered by declining.
    var secondaryLabel: String?
    var onSecondary: (() -> Void)?
    /// False for content that brings its own scroll view (the song search),
    /// which would otherwise collapse inside this one.
    var scrolls: Bool = true
    /// Nil hides the back control.
    var onBack: (() -> Void)?
    var onContinue: () -> Void = {}
    @ViewBuilder var content: () -> Content
    /// Under the buttons: "Already have an account? Log in".
    @ViewBuilder var footer: () -> Footer

    /// While typing, the screen is the keyboard's height shorter. The
    /// secondary line and the footer step aside so the form keeps that room;
    /// otherwise the consent row ended up clipped behind the button.
    @State private var isKeyboardUp = false

    var body: some View {
        VStack(spacing: 0) {
            navBar

            if scrolls {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        question
                        VStack(alignment: .leading, spacing: Meadow.Space.xl) { content() }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Meadow.margin)
                    .padding(.top, Meadow.Space.l)
                    .padding(.bottom, Meadow.Space.xl)
                }
                // `.always`, not `.basedOnSize`: a short form never scrolls,
                // and a scroll view that does not scroll never sees the
                // swipe down that puts the keyboard away.
                .scrollBounceBehavior(.always)
                .scrollDismissesKeyboard(.interactively)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    question
                        .padding(.horizontal, Meadow.margin)
                        .padding(.top, Meadow.Space.l)
                    content()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }

            actions
        }
        .background(Meadow.paper.ignoresSafeArea())
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardUp = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardUp = false
        }
    }

    /// Back on the left, progress centred on the screen rather than in the
    /// space left over, so it does not shift when there is no back button.
    private var navBar: some View {
        ZStack {
            if let step {
                MeadowStepProgress(count: OnboardingStep.order.count, index: step.index)
            }
            HStack {
                if let onBack {
                    MeadowBackButton(action: onBack)
                }
                Spacer()
            }
        }
        .frame(height: 44)
        .padding(.horizontal, Meadow.Space.l)
        .padding(.top, Meadow.Space.s)
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.s) {
            Text(title)
                .font(Meadow.headline(30))
                .tracking(Meadow.tracking(forSize: 30))
                .foregroundStyle(Meadow.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Meadow.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, Meadow.Space.xl)
    }

    private var actions: some View {
        VStack(spacing: Meadow.Space.s) {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(Meadow.statusError)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("signup.error")
            }

            if let continueLabel {
                MeadowButton(title: continueLabel, isEnabled: canContinue,
                             isLoading: isBusy, action: onContinue)
                    .accessibilityIdentifier(continueIdentifier)
            }

            if let secondaryLabel, let onSecondary, !isKeyboardUp {
                MeadowButton(title: secondaryLabel, style: .plain,
                             isEnabled: !isBusy, action: onSecondary)
                    .accessibilityIdentifier("signup.secondary")
            }

            if !isKeyboardUp { footer() }
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.top, Meadow.Space.s)
        .padding(.bottom, Meadow.Space.s)
    }
}

extension OnboardingScaffold where Footer == EmptyView {
    init(step: OnboardingStep?, title: String, subtitle: String? = nil,
         continueLabel: String?, canContinue: Bool = true, isBusy: Bool = false,
         errorMessage: String? = nil, continueIdentifier: String = "signup.continue",
         secondaryLabel: String? = nil, onSecondary: (() -> Void)? = nil,
         scrolls: Bool = true, onBack: (() -> Void)? = nil,
         onContinue: @escaping () -> Void = {},
         @ViewBuilder content: @escaping () -> Content) {
        self.init(step: step, title: title, subtitle: subtitle, continueLabel: continueLabel,
                  canContinue: canContinue, isBusy: isBusy, errorMessage: errorMessage,
                  continueIdentifier: continueIdentifier, secondaryLabel: secondaryLabel,
                  onSecondary: onSecondary, scrolls: scrolls, onBack: onBack,
                  onContinue: onContinue, content: content, footer: { EmptyView() })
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
