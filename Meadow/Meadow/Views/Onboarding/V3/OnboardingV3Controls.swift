import SwiftUI

/// The progress indicator: a thin stem that grows, not dots.
struct OnboardingV3Stem: View {
    var progress: Double

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(Meadow.progressTrack)
                .overlay(alignment: .leading) {
                    Capsule().fill(Meadow.accent)
                        .frame(width: max(6, proxy.size.width * progress))
                }
        }
        .frame(height: 4)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
    }
}

/// The one dark pill call to action, inverted in dark mode.
struct OnboardingV3CTA: View {
    var title: String
    var isLoading = false
    var isEnabled = true
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        MeadowDarkButton(title: title, isLoading: isLoading, inverted: scheme == .dark, action: action)
            .contentTransition(.opacity)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// The walk and the plant: the dark pill, pressed and held, its fill growing
/// with the progress. With Reduce Motion it is a plain tap, and VoiceOver and
/// Switch Control get an action that completes it at once.
struct OnboardingV3HoldButton: View {
    var title: String
    var systemImage = "figure.walk"
    var detail: String
    var progress: Double
    @Binding var isHolding: Bool
    /// Does the whole thing at once: the tap, and the accessibility action.
    var complete: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let ink: Color = scheme == .dark ? .black : .white
        HStack(spacing: Meadow.Space.s) {
            Image(systemName: systemImage)
            Text(reduceMotion ? title.replacingOccurrences(of: "Hold to ", with: "Tap to ") : title)
            if !detail.isEmpty { Text(detail).monospacedDigit().opacity(0.7) }
        }
        .font(.headline)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    scheme == .dark ? Color.white : Color.black
                    Meadow.accent.opacity(0.85).frame(width: proxy.size.width * progress)
                }
            }
        }
        .clipShape(Meadow.buttonShape)
        .scaleEffect(isHolding ? 0.97 : 1)
        .animation(Meadow.Motion.press, value: isHolding)
        .contentShape(Meadow.buttonShape)
        .gesture(press)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(detail)
        .accessibilityHint(reduceMotion ? "" : "Press and hold, or use the action to do it at once.")
        .accessibilityAction { complete() }
    }

    private var press: some Gesture {
        if reduceMotion {
            return AnyGesture(TapGesture().onEnded { complete() }.map { _ in () })
        }
        return AnyGesture(DragGesture(minimumDistance: 0)
            .onChanged { _ in if !isHolding { isHolding = true } }
            .onEnded { _ in isHolding = false }
            .map { _ in () })
    }
}

/// The bar that stays put across beats: back, the stem, Skip.
struct OnboardingV3Chrome: View {
    var step: OnboardingV3Step
    var back: () -> Void
    var skip: () -> Void

    var body: some View {
        HStack(spacing: Meadow.Space.m) {
            Button(action: back) {
                Image(systemName: "chevron.left").font(.headline)
                    .frame(width: 44, height: 44)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .opacity(step.allowsBack ? 1 : 0)
            .disabled(!step.allowsBack)
            .accessibilityLabel("Back")

            OnboardingV3Stem(progress: step.progress)
                .opacity(step == .welcome ? 0 : 1)

            Button("Skip", action: skip)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).frame(height: 44)
                .glassEffect(.regular.interactive(), in: .capsule)
                .opacity(step.showsSkip ? 1 : 0)
                .disabled(!step.showsSkip)
        }
        .foregroundStyle(Meadow.ink)
        .padding(.horizontal, Meadow.Space.l)
        // Fixed height: the bar never pushes the world down.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
