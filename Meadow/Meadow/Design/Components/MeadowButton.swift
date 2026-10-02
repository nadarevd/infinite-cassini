import SwiftUI

/// The signup and sign-in action: a 52pt pill in one of three weights.
///
/// Primary is the one way forward on a screen and is pinned to the bottom of
/// it. Secondary is an equal alternative that should not compete with it.
/// Plain is the quiet way out ("Not now", "Skip for now"), set as green text
/// so it is findable without reading as a second button.
///
/// The disabled primary is a solid muted fill with a ~40% label. The previous
/// treatment dimmed the whole control until it nearly vanished, and people
/// read a missing button as a broken screen rather than an unfinished form.
struct MeadowButton: View {
    enum Style { case primary, secondary, plain }

    var title: String
    var style: Style = .primary
    var isEnabled: Bool = true
    /// Swaps in a spinner and ignores taps, for actions that wait on the network.
    var isLoading: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    // Hidden rather than removed, so the pill keeps its width.
                    .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView().tint(label)
                }
            }
            .foregroundStyle(label)
            .frame(maxWidth: .infinity, minHeight: Meadow.controlHeight)
            .padding(.horizontal, Meadow.Space.l)
            .background(fill, in: Capsule())
            .overlay {
                if style == .secondary {
                    Capsule().strokeBorder(Meadow.fieldBorder, lineWidth: 1)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled || isLoading)
        .animation(Meadow.Motion.enter(0.2), value: isEnabled)
        .accessibilityValue(isLoading ? "Loading" : "")
    }

    private var fill: Color {
        switch style {
        case .primary:   return isEnabled ? Meadow.accent : Meadow.buttonDisabledFill
        case .secondary: return Meadow.fieldFill
        case .plain:     return .clear
        }
    }

    private var label: Color {
        guard isEnabled else { return Meadow.buttonDisabledLabel }
        switch style {
        case .primary:   return Meadow.onBrand
        case .secondary: return Meadow.ink
        case .plain:     return Meadow.accent
        }
    }
}

/// The small pill that sits at the end of a row ("Allow", "Settings").
///
/// Not a `MeadowButton`: a row action is answered in place, so it is sized to
/// its label and stays out of the way of the row's own text.
struct MeadowRowAction: View {
    var title: String
    var isProminent: Bool = false
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isProminent ? Meadow.onBrand : Meadow.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 32)
                .background(isProminent ? Meadow.accent : Meadow.ink.opacity(0.08), in: Capsule())
                // Drawn at 32pt, hit at 44: the row is the thing being read,
                // the pill only needs to be easy to press.
                .contentShape(.rect.inset(by: -6))
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.55)
    }
}

/// Where you are in the signup funnel: one short segment per step, the current
/// one doubled, the ones behind it filled.
///
/// Lives in the nav bar beside the back button. It used to sit above the
/// primary button, where it fought the footnotes for the same strip of screen
/// and pushed the button off the thumb.
struct MeadowStepProgress: View {
    var count: Int
    /// Zero-based.
    var index: Int

    var body: some View {
        HStack(spacing: Meadow.Space.xs) {
            ForEach(0..<count, id: \.self) { step in
                Capsule()
                    .fill(step <= index ? Meadow.accent : Meadow.progressTrack)
                    .frame(width: step == index ? 24 : 12, height: 4)
            }
        }
        .animation(Meadow.Motion.enter(0.25), value: index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(index + 1) of \(count)")
    }
}

/// The round back control in the signup nav bar.
struct MeadowBackButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.body.weight(.semibold))
                .foregroundStyle(Meadow.ink)
                .frame(width: 44, height: 44)
                .background(Meadow.raised, in: Circle())
                .overlay(Circle().strokeBorder(Meadow.fieldBorder, lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("Back")
        .accessibilityIdentifier("signup.back")
    }
}

#Preview("Buttons") {
    VStack(spacing: 12) {
        MeadowButton(title: "Continue") {}
        MeadowButton(title: "Continue", isEnabled: false) {}
        MeadowButton(title: "Continue", isLoading: true) {}
        MeadowButton(title: "Send it again", style: .secondary) {}
        MeadowButton(title: "Not now", style: .plain) {}
        MeadowStepProgress(count: 6, index: 2)
        MeadowBackButton {}
    }
    .padding(24)
    .background(Meadow.paper)
}
