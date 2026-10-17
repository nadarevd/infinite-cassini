import SwiftUI

/// What a `MeadowField` is saying about its contents, separate from focus.
enum MeadowFieldStatus: Equatable {
    case neutral
    /// The helper turns green and gains a check.
    case valid
    /// The ring and the helper turn red, and the helper gains an icon.
    case error
    /// Shown at 55% and ignores touches.
    case disabled
}

/// The control at the field's trailing end, inside a 44×44 hit area.
enum MeadowFieldAccessory {
    case none
    /// Shown only while there is text to clear.
    case clear(() -> Void)
    /// Show/hide for a password.
    case reveal(isRevealed: Bool, toggle: () -> Void)
    /// "6/20", for limited fields.
    case count(Int, limit: Int)
    /// The server is being asked.
    case checking
    /// The server said yes.
    case available
    /// What was typed cannot be used.
    case error
}

/// The one text field every signup and sign-in screen uses.
///
/// A persistent label above the box, the box itself, an optional accessory at
/// its trailing end, and one helper line under it. Placeholder-as-label was
/// the old pattern, and it failed the moment anything was typed: the field no
/// longer said what it was for, which is exactly when somebody checks.
///
/// The caller still owns the input — a `TextField` or `SecureField` with its
/// own `textContentType`, keyboard and focus binding — because those are what
/// Password AutoFill and email autofill key off, and wrapping them in a
/// generic string binding would hide them from the system.
struct MeadowField<Input: View>: View {
    typealias Status = MeadowFieldStatus

    /// Every look the design defines, resolved from status, focus and text.
    /// Exposed so previews and tests can name a state rather than rebuild it.
    enum FieldState: Equatable { case empty, focused, filled, valid, error, disabled }

    typealias Accessory = MeadowFieldAccessory

    var label: String
    var helper: String?
    var status: Status = .neutral
    /// Fixed text before the input, such as "@" on a handle.
    var prefix: String?
    var accessory: Accessory = .none
    /// Whether there is text, for the clear button and the resolved state.
    var hasText: Bool = false
    /// Drives the focus ring. The caller owns the `@FocusState`, because only
    /// it knows what the other fields are.
    var isFocused: Bool = false
    /// Called when the *box* is tapped, not just the glyphs inside it.
    ///
    /// Without this a `TextField` is only hittable where its text actually is —
    /// an empty field is a few points wide and the padding around it does
    /// nothing. That is what made the first version of these forms feel broken.
    var onActivate: (() -> Void)?
    @ViewBuilder var input: () -> Input

    @ScaledMetric(relativeTo: .body) private var height = Meadow.controlHeight
    @Environment(\.meadowFieldCorner) private var corner

    var state: FieldState {
        switch status {
        case .disabled: return .disabled
        case .error:    return .error
        case .valid:    return .valid
        case .neutral:  return isFocused ? .focused : (hasText ? .filled : .empty)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.s) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Meadow.inkSecondary)
                // The input carries its own spoken label; reading this as well
                // would say every field's name twice.
                .accessibilityHidden(true)

            box

            if let helper {
                helperLine(helper)
            }
        }
        .opacity(status == .disabled ? 0.55 : 1)
        .disabled(status == .disabled)
        .animation(Meadow.Motion.enter(0.16), value: isFocused)
        .animation(Meadow.Motion.enter(0.16), value: status)
    }

    private var box: some View {
        HStack(spacing: 2) {
            if let prefix {
                Text(prefix)
                    .foregroundStyle(Meadow.inkSecondary)
                    .accessibilityHidden(true)
            }
            input()
                .foregroundStyle(Meadow.ink)
                // The cursor takes the ring's green, so the focused field is
                // the one place on screen the eye is pulled to.
                .tint(Meadow.fieldBorderFocused)
                .frame(maxWidth: .infinity, alignment: .leading)

            accessoryView
        }
        .font(.body)
        .padding(.leading, Meadow.Space.l)
        .padding(.trailing, Meadow.Space.xs)
        .frame(minHeight: height)
        .background(isFocused ? Meadow.fieldFillFocused : Meadow.fieldFill, in: shape)
        // The glow is a ring drawn outside the border and behind the fill, so
        // only its outer half shows: a halo, not a blur over the text.
        .background {
            if isFocused && status != .error {
                shape.stroke(Meadow.fieldFocusGlow, lineWidth: 8)
            }
        }
        .overlay(shape.strokeBorder(ringColor, lineWidth: ringWidth))
        // The whole box, including the padding, is the target.
        .contentShape(.rect)
        .onTapGesture { onActivate?() }
    }

    private var ringColor: Color {
        if status == .error { return Meadow.statusError }
        return isFocused ? Meadow.fieldBorderFocused : Meadow.fieldBorder
    }

    private var ringWidth: CGFloat {
        status == .error || isFocused ? 1.5 : 1
    }

    @ViewBuilder
    private var accessoryView: some View {
        Group {
            switch accessory {
            case .none:
                EmptyView()
            case .clear(let clear):
                if hasText && isFocused {
                    Button(action: clear) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Meadow.inkSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear text")
                }
            case .reveal(let isRevealed, let toggle):
                Button(action: toggle) {
                    Image(systemName: isRevealed ? "eye.slash" : "eye")
                        .foregroundStyle(Meadow.inkSecondary)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isRevealed ? "Hide password" : "Show password")
            case .count(let count, let limit):
                Text("\(count)/\(limit)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(count > limit ? Meadow.statusError : Meadow.inkSecondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("\(count) of \(limit) characters")
            case .checking:
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Checking")
            case .available:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Meadow.statusSuccess)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Available")
            case .error:
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(Meadow.statusError)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
            }
        }
        .font(.body)
        .transition(.opacity.combined(with: .scale(scale: 0.85)))
    }

    private func helperLine(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            switch status {
            case .valid:
                Image(systemName: "checkmark.circle.fill")
            case .error:
                Image(systemName: "exclamationmark.circle.fill")
            default:
                EmptyView()
            }
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(helperColor)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var helperColor: Color {
        switch status {
        case .valid: return Meadow.statusSuccess
        case .error: return Meadow.statusError
        default:     return Meadow.inkSecondary
        }
    }
}

#Preview("Field states") {
    VStack(spacing: 16) {
        MeadowField(label: "Email", helper: "Never shown on your profile.") {
            TextField("you@example.com", text: .constant(""))
        }
        MeadowField(label: "Password", helper: "Good to go.", status: .valid,
                    accessory: .reveal(isRevealed: false, toggle: {}), hasText: true, isFocused: true) {
            SecureField("Password", text: .constant("correct-horse"))
        }
        MeadowField(label: "Handle", helper: "@olivia is taken.", status: .error, prefix: "@",
                    accessory: .error, hasText: true) {
            TextField("yourname", text: .constant("olivia"))
        }
        MeadowField(label: "Email", status: .disabled) {
            TextField("you@example.com", text: .constant(""))
        }
    }
    .padding(24)
    .background(Meadow.paper)
}

extension EnvironmentValues {
    /// The field box's corner. Meadow's own forms keep `Meadow.fieldCorner`;
    /// onboarding v3's full-screen account form uses the iOS inset-field
    /// radius, so it reads as a system form rather than a stack of cards.
    @Entry var meadowFieldCorner: CGFloat = Meadow.fieldCorner
}
