import SwiftUI

/// The frame every funnel screen shares: mark, progress, headline, one thought,
/// and thumb-zone navigation.
///
/// Screens supply only their question and their content — keeping the chrome
/// here is what stops eight steps drifting into eight layouts.
struct OnboardingScaffold<Content: View>: View {
    var progress: Double
    var title: String
    var subtitle: String?
    /// Nil hides the back control (first step in a flow).
    var onBack: (() -> Void)?
    var canContinue: Bool
    var isBusy: Bool = false
    var continueLabel: String?
    var onContinue: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title)
                            .font(Meadow.headline())
                            .tracking(Meadow.tracking(forSize: 30))
                            .foregroundStyle(Meadow.ink)
                            .fixedSize(horizontal: false, vertical: true)

                        if let subtitle {
                            Text(subtitle)
                                .font(Meadow.subhead)
                                .foregroundStyle(Meadow.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 28)

                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Meadow.margin)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)

            footer
        }
        .background(Meadow.paper.ignoresSafeArea())
    }

    private var header: some View {
        VStack(spacing: 14) {
            MeadowMark(height: 26)
            MeadowProgressBar(progress: progress)
                .padding(.horizontal, Meadow.margin)
        }
        .padding(.top, 6)
    }

    private var footer: some View {
        HStack {
            if let onBack {
                MeadowNavButton(direction: .back, action: onBack)
            }

            Spacer()

            if let continueLabel {
                // Some steps deserve a worded commitment rather than an arrow.
                Button(action: onContinue) {
                    HStack(spacing: 8) {
                        if isBusy { ProgressView().controlSize(.small).tint(Meadow.onAccent) }
                        Text(continueLabel).font(.headline)
                    }
                    .foregroundStyle(canContinue ? Meadow.onAccent : Meadow.inkSecondary)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 18)
                    .background(canContinue ? Meadow.accent : Meadow.surfaceRaised, in: Capsule())
                }
                .buttonStyle(.pressable)
                .disabled(!canContinue || isBusy)
            } else {
                MeadowNavButton(isEnabled: canContinue, isBusy: isBusy, action: onContinue)
            }
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.top, 8)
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
