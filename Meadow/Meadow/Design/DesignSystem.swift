import SwiftUI
import UIKit

/// Meadow's design language, stated once.
///
/// The principles, so later screens don't have to re-derive them:
///
/// 1. **One thought per screen.** A question, a claim, or a choice — never a
///    wall of fields. Onboarding is a conversation, not a form.
/// 2. **Progress is always visible.** People finish what they can see the end of.
/// 3. **Plain language, set large.** Headlines are questions or statements in
///    the second person, left-aligned, heavy, tight. No marketing voice.
/// 4. **Reassurance sits next to the ask,** not in a policy page — a lock glyph
///    and one line, at the moment the data is requested.
/// 5. **Navigation lives in the thumb zone.** Forward bottom-right, back
///    bottom-left, disabled states visible rather than hidden.
/// 6. **The brand takes the screen during waits,** so latency reads as
///    intention.
/// 7. **Light and dark are one system.** Every colour below is semantic and
///    resolves per appearance; no screen hardcodes black or white.
enum Meadow {

    // MARK: - Colour

    /// Page background. Warm paper in light, near-black with a green cast in
    /// dark — never pure #FFF or #000, which read as unfinished.
    static let paper = adaptive(light: (0.988, 0.980, 0.965), dark: (0.043, 0.059, 0.047))

    /// Cards, fields, and anything raised off the page.
    static let surface = adaptive(light: (1.0, 1.0, 1.0), dark: (0.094, 0.114, 0.098))

    /// A second step up — used for pressed states and nested rows.
    static let surfaceRaised = adaptive(light: (0.965, 0.969, 0.957), dark: (0.137, 0.161, 0.141))

    /// Inputs. Recessed rather than raised — a text field is a well you type
    /// into, and `surface` being pure white on off-white paper left every field
    /// reading as a hairline outline with nothing inside it.
    static let field = adaptive(light: (0.937, 0.941, 0.925), dark: (0.114, 0.137, 0.118))

    /// A control that is present but not yet available. Distinct from `border`
    /// so that a disabled button is unmistakably a button.
    static let disabledFill = adaptive(light: (0.878, 0.886, 0.867), dark: (0.176, 0.200, 0.180))

    /// Hairlines and dividers.
    static let border = adaptive(light: (0.878, 0.886, 0.867), dark: (0.196, 0.220, 0.200))

    /// Primary type.
    static let ink = adaptive(light: (0.055, 0.075, 0.059), dark: (0.965, 0.973, 0.961))

    /// Supporting type — captions, helper text, inactive labels.
    static let inkSecondary = adaptive(light: (0.365, 0.396, 0.373), dark: (0.635, 0.667, 0.643))

    /// A panel sitting *inside* glass.
    ///
    /// `secondarySystemBackground` is opaque, which was fine against the old
    /// frosted material and reads as a stack of solid cards glued onto Liquid
    /// Glass. This recedes instead, so the glass stays the surface and the
    /// panels are dents in it. `.primary` so it inverts with the appearance
    /// rather than assuming a dark map underneath.
    /// Where safety reports and data requests reach a person.
    ///
    /// Guideline 1.2 requires this to be published and to work — a reviewer
    /// does email it. One constant, because it appears in Settings, in the
    /// legal pages, and in the App Store listing, and those three disagreeing
    /// is its own rejection.
    static let supportEmail = "support@plantasong.com"

    static let onGlass = Color.primary.opacity(0.08)

    /// The hairline that gives an `onGlass` panel an edge without a fill.
    static let onGlassEdge = Color.primary.opacity(0.07)

    /// Meadow+. The paid tier's own colour, so the upsell never has to borrow
    /// the accent and read like an ordinary action.
    static let plus = adaptive(light: (0.78, 0.60, 0.16), dark: (0.95, 0.78, 0.30))

    /// The one accent. Meadow green in both appearances, lifted slightly in
    /// dark so it holds contrast against near-black.
    static let accent = adaptive(light: (0.204, 0.780, 0.349), dark: (0.247, 0.851, 0.408))

    /// The saturated green the welcome backdrop is built from (#009E28).
    static let heroGreen = Color(red: 0.0, green: 0.620, blue: 0.157)

    /// Type that sits on top of `accent`.
    static let onAccent = Color.white

    // MARK: - Form colour (Onboarding v2)
    //
    // The signup and sign-in screens share one field and one button language,
    // and these are its colours, named after the "Meadow Colors" variables in
    // the design file so a value can be checked against Figma by name.

    /// A raised panel: the chosen song, the back button.
    static let raised = adaptive(light: (1.0, 1.0, 1.0), dark: (0.078, 0.102, 0.086))

    /// Inside a text field at rest. Lighter than the page by a step, so the
    /// box reads as a box before the hairline does any work.
    static let fieldFill = adaptive(light: (1.0, 1.0, 1.0), dark: (0.082, 0.106, 0.090))

    /// Inside a text field that has the keyboard.
    static let fieldFillFocused = adaptive(light: (1.0, 1.0, 1.0), dark: (0.094, 0.129, 0.106))

    /// The hairline around a field at rest. Translucent, so it sits on any fill.
    static let fieldBorder = adaptive(light: (0, 0, 0), dark: (1, 1, 1), alpha: (0.12, 0.10))

    /// The ring around the focused field, and the cursor inside it.
    static let fieldBorderFocused = adaptive(light: (0.184, 0.659, 0.392), dark: (0.263, 0.780, 0.478))

    /// The soft halo outside the focus ring.
    static let fieldFocusGlow = adaptive(light: (0.184, 0.659, 0.392), dark: (0.263, 0.780, 0.478),
                                         alpha: (0.18, 0.22))

    /// Something is wrong with what was typed. Lifted in dark so red text
    /// still reads on near-black.
    static let statusError = adaptive(light: (0.843, 0, 0.082), dark: (1.0, 0.420, 0.380))

    /// What was typed is good. Darker than `accent` in light, because helper
    /// text at 13pt needs more contrast than a filled button does.
    static let statusSuccess = adaptive(light: (0.118, 0.557, 0.306), dark: (0.357, 0.851, 0.549))

    /// A primary button that is not available yet. Solid, never a ghost: a
    /// disabled button is still a button, it is just not one you can press.
    static let buttonDisabledFill = adaptive(light: (0.894, 0.910, 0.894), dark: (0.129, 0.165, 0.141))

    /// The label on `buttonDisabledFill`. Quiet, but still legible, which is
    /// the difference from the near-invisible label this replaced.
    static let buttonDisabledLabel = adaptive(light: (0, 0, 0), dark: (1, 1, 1), alpha: (0.38, 0.42))

    /// Type on the green primary button. Dark rather than white: white on
    /// Meadow green fails contrast at body size; this passes in both modes.
    static let onBrand = Color(red: 0.024, green: 0.129, blue: 0.059)

    /// Fills the "you are here" portion of a progress bar.
    static let progressTrack = adaptive(light: (0.886, 0.894, 0.875), dark: (0.180, 0.204, 0.184))

    // MARK: - Type
    //
    // Sizes are relative to a text style so Dynamic Type still scales them,
    // with tracking tightened as the type grows — large text reads too loose
    // at default spacing.

    /// Screen headline: the question or claim. SF Pro, per the design file —
    /// not the rounded face.
    static func headline(_ size: CGFloat = 34) -> Font {
        .system(size: size, weight: .bold)
    }

    /// Tracking is size-specific: large type reads too loose at default
    /// spacing, small type too tight. One fixed value is wrong somewhere.
    static func tracking(forSize size: CGFloat) -> CGFloat {
        switch size {
        case 40...:  return -1.4
        case 30..<40: return -0.9
        case 24..<30: return -0.5
        default:      return -0.2
        }
    }

    /// Supporting line under a headline.
    static let subhead = Font.system(.body)

    /// Helper and reassurance text.
    static let helper = Font.system(.footnote)

    /// Headline with chosen words lifted into the accent colour.
    ///
    /// Built as an `AttributedString` rather than concatenated `Text` — `+` on
    /// `Text` is deprecated in iOS 26, and this keeps the whole line one
    /// element for VoiceOver and line-breaking.
    static func emphasised(_ text: String, words: [String]) -> AttributedString {
        var attributed = AttributedString(text)
        for word in words {
            var searchRange = attributed.startIndex..<attributed.endIndex
            while let found = attributed[searchRange].range(of: word) {
                attributed[found].foregroundColor = accent
                searchRange = found.upperBound..<attributed.endIndex
            }
        }
        return attributed
    }

    // MARK: - Motion
    //
    // SwiftUI's built-in curves are the same "too weak" defaults the web has:
    // they lack the punch that makes motion read as intentional. These are
    // explicit curves, and every duration is under the 300ms ceiling for UI.

    enum Motion {
        /// Strong ease-out — the default for anything entering or exiting.
        /// Starts fast, so the user sees movement at the instant they look.
        static func enter(_ duration: Double = 0.24) -> Animation {
            .timingCurve(0.23, 1, 0.32, 1, duration: duration)
        }

        /// Strong ease-in-out, for things moving across the screen.
        static func move(_ duration: Double = 0.28) -> Animation {
            .timingCurve(0.77, 0, 0.175, 1, duration: duration)
        }

        /// Press feedback. Short enough to feel like the button heard you.
        static let press = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.16)

        /// Exits are faster than entrances: the user has already decided.
        static func exit(_ duration: Double = 0.18) -> Animation {
            .timingCurve(0.23, 1, 0.32, 1, duration: duration)
        }

        /// Delay between staggered items. Long enough to read as a cascade,
        /// short enough not to feel slow.
        static let stagger: Double = 0.045
    }

    // MARK: - Metrics

    /// Horizontal page margin. One value, everywhere.
    static let margin: CGFloat = 24

    /// The spacing scale. Every gap on a signup screen is one of these six;
    /// a 10 or an 18 is a sign something was nudged by eye.
    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    /// Height of a text field and of a button. Equal on purpose, so a form and
    /// its action read as one column of the same thing.
    static let controlHeight: CGFloat = 52
    /// A field's corner. Continuous, to match the system's own shapes.
    static let fieldCorner: CGFloat = 16
    static let fieldRadius: CGFloat = 14
    static let cardRadius: CGFloat = 20
    /// Diameter of the circular forward/back controls.
    static let navButton: CGFloat = 60

    // MARK: - Plumbing

    private static func adaptive(light: (Double, Double, Double),
                                 dark: (Double, Double, Double),
                                 alpha: (light: Double, dark: Double) = (1, 1)) -> Color {
        Color(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let c = isDark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: isDark ? alpha.dark : alpha.light)
        })
    }
}

// MARK: - Shared components

/// Thin rule showing how far through a flow you are.
struct MeadowProgressBar: View {
    /// 0...1
    var progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Meadow.progressTrack)
                Capsule()
                    .fill(Meadow.accent)
                    .frame(width: max(0, min(1, progress)) * geo.size.width)
            }
        }
        .frame(height: 4)
        .animation(.snappy(duration: 0.3), value: progress)
        .accessibilityHidden(true)
    }
}

/// Circular forward / back control. Disabled stays visible — hiding it makes
/// people wonder whether the screen is broken.
struct MeadowNavButton: View {
    enum Direction { case forward, back }

    var direction: Direction = .forward
    var isEnabled: Bool = true
    var isBusy: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(fill)
                    .overlay(
                        Circle().stroke(Meadow.border,
                                        lineWidth: direction == .forward && !isEnabled ? 1 : 0))
                if isBusy {
                    ProgressView().tint(Meadow.onAccent)
                } else {
                    Image(systemName: direction == .forward ? "arrow.right" : "arrow.left")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(foreground)
                }
            }
            .frame(width: Meadow.navButton, height: Meadow.navButton)
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled || isBusy)
        .animation(.snappy(duration: 0.2), value: isEnabled)
        .accessibilityLabel(direction == .forward ? "Continue" : "Back")
    }

    private var fill: Color {
        switch direction {
        case .forward: return isEnabled ? Meadow.accent : Meadow.disabledFill
        case .back:    return Meadow.surface
        }
    }

    private var foreground: Color {
        switch direction {
        case .forward: return isEnabled ? Meadow.onAccent : Meadow.inkSecondary
        case .back:    return Meadow.ink
        }
    }
}

/// A reassurance line: lock glyph plus one sentence, placed directly under the
/// field it's reassuring about.
struct MeadowReassurance: View {
    var text: String
    var symbol: String = "lock.fill"

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: symbol)
                .font(.caption2)
            Text(text)
                .font(Meadow.helper)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Meadow.inkSecondary)
        .accessibilityElement(children: .combine)
    }
}

/// Soft-filled text field matching the system's field treatment.
struct MeadowField<Content: View>: View {
    var label: String?
    /// Drives the focus ring. The caller owns the `@FocusState`, because only
    /// it knows what the other fields are.
    var isFocused: Bool = false
    /// Called when the *box* is tapped, not just the glyphs inside it.
    ///
    /// Without this a `TextField` is only hittable where its text actually is —
    /// an empty field is a few points wide and the 16pt of padding around it
    /// does nothing. That is what made these forms feel unusable.
    var onActivate: (() -> Void)?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let label {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(Meadow.inkSecondary)
            }
            content()
                .font(.body)
                .foregroundStyle(Meadow.ink)
                .tint(Meadow.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        // Comfortably past the 44pt minimum target, and tall enough that the
        // box reads as something you press.
        .frame(minHeight: 54)
        .background(Meadow.field,
                    in: RoundedRectangle(cornerRadius: Meadow.fieldRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Meadow.fieldRadius, style: .continuous)
                .stroke(isFocused ? Meadow.accent : Meadow.border,
                        lineWidth: isFocused ? 1.5 : 1))
        .animation(Meadow.Motion.enter(0.16), value: isFocused)
        // The whole box, including the padding, is the target.
        .contentShape(.rect)
        .onTapGesture { onActivate?() }
    }
}


/// The app's primary action: a full-width green pill, optionally led by a glyph.
extension Meadow {
    /// Actions are rounded rectangles, not capsules — the design's corner, and
    /// it stops a full-width label reading as a lozenge.
    static var buttonShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
    }
}

struct MeadowPrimaryButton: View {
    var title: String
    var systemImage: String?
    var isEnabled: Bool = true
    var isBusy: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isBusy {
                    ProgressView().controlSize(.small).tint(Meadow.onAccent)
                } else if let systemImage {
                    Image(systemName: systemImage).font(.headline)
                }
                Text(title).font(.headline)
            }
            // Not `onAccent` unconditionally: white on the disabled fill is
            // invisible on paper, which is what made the button vanish.
            .foregroundStyle(isEnabled ? Meadow.onAccent : Meadow.inkSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(isEnabled ? Meadow.accent : Meadow.disabledFill, in: Meadow.buttonShape)
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled || isBusy)
    }
}

/// The dark counterpart, used where the design pairs a green action with a
/// second, equally weighted one (Apple sign-in and its stand-in).
struct MeadowDarkButton: View {
    var title: String
    var systemImage: String?
    /// Swaps the label for a spinner and ignores taps, for actions that wait
    /// on the network.
    var isLoading = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                HStack(spacing: 10) {
                    if let systemImage {
                        Image(systemName: systemImage).font(.headline)
                    }
                    Text(title).font(.headline)
                }
                // Hidden rather than removed, so the button keeps its size.
                .opacity(isLoading ? 0 : 1)

                if isLoading {
                    ProgressView().tint(.white)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(Color.black, in: Meadow.buttonShape)
        }
        .buttonStyle(.pressable)
        .disabled(isLoading)
        .accessibilityValue(isLoading ? "Loading" : "")
    }
}


/// Every pressable surface in Meadow scales slightly under the finger.
///
/// Without it a button gives no sign it heard the tap until the next screen
/// arrives — the single cheapest thing that makes an interface feel alive.
struct PressableButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(Meadow.Motion.press, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

/// Fades and lifts content in, one item after another.
///
/// Entrances start at 0.98 and 8pt, never from zero — nothing in the real
/// world appears from nothing, and a scale-from-zero reads as a glitch.
struct StaggeredAppear: ViewModifier {
    var index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.98)
            .offset(y: shown || reduceMotion ? 0 : 8)
            .onAppear {
                guard !reduceMotion else { shown = true; return }
                withAnimation(Meadow.Motion.enter(0.34)
                    .delay(Double(index) * Meadow.Motion.stagger)) {
                    shown = true
                }
            }
    }
}

extension View {
    func staggered(_ index: Int) -> some View {
        modifier(StaggeredAppear(index: index))
    }
}

// MARK: - Progress

/// The progress stepper: one capsule per step, the current one widened.
///
/// Shared by the tour and the signup funnel on purpose. They are one journey,
/// and the funnel used to switch from this to a green bar and then to a row of
/// ink rules — three progress designs inside one flow, which is the most
/// visible kind of inconsistency there is.
///
/// `onSelect` is what separates the two uses: the tour lets you jump, a form
/// cannot. Passing nil leaves it as an indicator, correctly labelled as one.
struct MeadowStepper: View {
    var count: Int
    var index: Int
    var onSelect: ((Int) -> Void)?

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { step in
                if let onSelect {
                    Button { onSelect(step) } label: { capsule(step) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Step \(step + 1) of \(count)")
                        .accessibilityAddTraits(step == index ? [.isSelected, .isButton] : .isButton)
                } else {
                    capsule(step)
                }
            }
        }
        .animation(Meadow.Motion.enter(0.25), value: index)
        .accessibilityElement(children: onSelect == nil ? .ignore : .contain)
        .accessibilityLabel(onSelect == nil ? "Step \(index + 1) of \(count)" : "")
    }

    private func capsule(_ step: Int) -> some View {
        Capsule()
            .fill(step == index ? Meadow.accent : Meadow.progressTrack)
            .frame(width: step == index ? 26 : 8, height: 8)
            // An 8pt dot is far under the 44pt minimum, so the target is padded
            // out well past what is drawn.
            .contentShape(.rect.inset(by: -12))
    }
}

/// The outlined pill a profile uses for its own actions.
struct ProfileActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            // Deliberately untinted. Meadow's own ink, surface and border all
            // carry a little green, and stacked under the gold Meadow+ pill
            // that read as a third brand colour in one band of the profile.
            // System semantics keep these as what they are: plain actions.
            .foregroundStyle(.primary)
            .padding(.vertical, 11)
            .background(.clear, in: Capsule())
            .overlay(Capsule().strokeBorder(Color(.separator), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Meadow.Motion.press, value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == ProfileActionButtonStyle {
    static var profileAction: ProfileActionButtonStyle { ProfileActionButtonStyle() }
}

/// A Previous / Next / Done bar above the keyboard.
///
/// iOS gives forms this for free on the web and nowhere else. Without it the
/// only way between fields is to dismiss the keyboard, find the next box, and
/// tap it — which on a screen where the keyboard covers half the form means
/// scrolling blind. Return moves forward; this bar also moves back.
struct MeadowKeyboardBar<Field: Hashable>: ViewModifier {
    var focus: FocusState<Field?>.Binding
    var order: [Field]

    private var index: Int? { focus.wrappedValue.flatMap { order.firstIndex(of: $0) } }

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button {
                    if let index, index > 0 { focus.wrappedValue = order[index - 1] }
                } label: {
                    Image(systemName: "chevron.up")
                }
                .disabled((index ?? 0) == 0)
                .accessibilityLabel("Previous field")

                Button {
                    if let index, index < order.count - 1 { focus.wrappedValue = order[index + 1] }
                } label: {
                    Image(systemName: "chevron.down")
                }
                .disabled(index == nil || index == order.count - 1)
                .accessibilityLabel("Next field")

                Spacer()

                Button("Done") { focus.wrappedValue = nil }
                    .fontWeight(.semibold)
            }
        }
    }
}

extension View {
    func meadowKeyboardBar<Field: Hashable>(focus: FocusState<Field?>.Binding,
                                           order: [Field]) -> some View {
        modifier(MeadowKeyboardBar(focus: focus, order: order))
    }
}
