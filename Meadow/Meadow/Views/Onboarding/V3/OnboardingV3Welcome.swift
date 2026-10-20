#if DEBUG
import SwiftUI

/// Beat 1, "Welcome v4.1 · cities + markers" (Figma `Meadow/Onboarding`,
/// frames 568:1741 light and 568:1849 dark): the city drum headline over
/// the sky, then Apple, the tour and log in.
///
/// The sky itself is `OnboardingV3WelcomeSky`, drawn by the world behind
/// the beats, so it is still there while the dive's clouds close over it.
struct OnboardingV3WelcomePanel: View {
    /// The guest's own city, when it is already known without asking.
    var homeCity: String?
    var onApple: () -> Void
    var onTour: () -> Void
    var onLogIn: () -> Void

    var body: some View {
        GeometryReader { proxy in
            // The headline sits where the sky fades into the page (452 of
            // the sky's 600 in the frame), and gives way on short phones.
            let sky = OnboardingV3WelcomeSky.height(width: proxy.size.width)
            let headlineTop = max(0, sky * 452 / 600 - proxy.safeAreaInsets.top)
            VStack(spacing: 0) {
                Spacer(minLength: Meadow.Space.l).frame(maxHeight: headlineTop)
                VStack(spacing: 12) {
                    OnboardingV3DrumLine(homeCity: homeCity)
                    Text("Songs left by people who were here.\nWalk up to one to hear it.")
                        .font(.body)
                        .lineSpacing(2)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Meadow.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Meadow.margin)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                Spacer(minLength: Meadow.Space.l)
                actions
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            AppleSignInButton(onFinished: onApple, adaptsToScheme: true, isPill: true)
            // Apple sign-in skips the account form's checkbox, so the
            // agreement is stated where the tap happens, as in the release flow.
            Text(TermsAgreement.text(prefix: "By continuing, you agree to the"))
                .font(.caption)
                .foregroundStyle(Meadow.inkSecondary)
                .tint(Meadow.link)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onTour) {
                Text("Take a quick tour")
                    .font(.headline)
                    .foregroundStyle(Meadow.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Meadow.field, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.pressable)
            Button(action: onLogIn) {
                Text("Already have an account? \(Text("Log In").fontWeight(.semibold).foregroundStyle(Meadow.ink))")
                    .font(.subheadline)
                    .foregroundStyle(Meadow.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .accessibilityLabel("Log in")
            .accessibilityHint("Already have an account")
        }
        .padding(.horizontal, Meadow.margin)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// "What's playing in / *City*?": the second line rolls through
/// `OnboardingV3Drum.cities` on a drum. Only the city line moves, and the
/// "?" rides with it. VoiceOver hears one static line and no changes.
struct OnboardingV3DrumLine: View {
    var homeCity: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @State private var drum: OnboardingV3Drum?

    /// Restarts the drum's clock whenever any of these change.
    private struct Run: Equatable {
        var style: OnboardingV3Drum.Style
        var isActive: Bool
        var home: String?
    }

    static func style(reduceMotion: Bool, voiceOver: Bool, typeSize: DynamicTypeSize) -> OnboardingV3Drum.Style {
        if voiceOver || typeSize.isAccessibilitySize { return .still }
        return reduceMotion ? .fade : .roll
    }

    var body: some View {
        let style = Self.style(reduceMotion: reduceMotion, voiceOver: voiceOver, typeSize: typeSize)
        VStack(spacing: 0) {
            if style == .still {
                Text("What’s playing\nnear you?")
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("What’s playing in")
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                window(drum ?? OnboardingV3Drum(style: style, now: 0))
            }
        }
        .scaledFont(46, design: .serif, relativeTo: .largeTitle)
        .tracking(-0.5)
        .multilineTextAlignment(.center)
        .foregroundStyle(Meadow.ink)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("What’s playing near you?")
        .accessibilityAddTraits(.isHeader)
        .task(id: Run(style: style, isActive: scenePhase == .active, home: homeCity)) {
            await run(style: style, isActive: scenePhase == .active)
        }
        .onDisappear { drum?.pause() }
    }

    /// One line tall, plus room for ascenders and descenders, clipped: the
    /// cities roll through it and never over the line above.
    private func window(_ drum: OnboardingV3Drum) -> some View {
        ZStack {
            Self.face("Toronto").hidden()
            OnboardingV3DrumFaces(drum: drum)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .clipped()
        .padding(.vertical, -8)
    }

    static func face(_ city: String) -> Text {
        // A hair space: the italic overhang otherwise touches the upright "?".
        Text("\(Text(city).italic())\u{200A}?")
    }

    private func run(style: OnboardingV3Drum.Style, isActive: Bool) async {
        func now() -> Double { Date.now.timeIntervalSinceReferenceDate }
        guard isActive, style != .still else {
            drum?.pause()
            return
        }
        if drum?.style != style { drum = OnboardingV3Drum(style: style, now: now()) }
        drum?.resume(now())
        if let homeCity { drum?.land(on: homeCity, now: now()) }
        while !Task.isCancelled, let next = drum?.nextChange {
            try? await Task.sleep(for: .seconds(max(0, next - now())))
            guard !Task.isCancelled else { return }
            drum?.tick(now())
        }
    }
}

/// The two faces on the drum: the city leaving and the one arriving. One
/// change is a keyframed progress from 0 to 1 (the roll's curve, then a
/// small spring settle past it); each face's angle, lift, opacity and blur
/// are read from it.
private struct OnboardingV3DrumFaces: View {
    var drum: OnboardingV3Drum

    /// The drum's radius: how far a face travels up or down as it turns away.
    static let radius: CGFloat = 22

    var body: some View {
        let style = drum.style
        let duration = drum.changeDuration
        ZStack {
            if let previous = drum.previous { faceView(previous) }
            faceView(drum.city)
        }
        .keyframeAnimator(initialValue: 1.0, trigger: drum.changes) { content, progress in
            content
                .environment(\.drumProgress, drum.changes == 0 ? 1 : progress)
        } keyframes: { _ in
            KeyframeTrack {
                MoveKeyframe(0)
                if style == .fade {
                    LinearKeyframe(1, duration: duration, timingCurve: .easeInOut)
                } else {
                    // About 3 degrees past, then settle.
                    LinearKeyframe(1 + 3.0 / 90, duration: duration * 0.85,
                                   timingCurve: .bezier(startControlPoint: UnitPoint(x: 0.3, y: 0),
                                                        endControlPoint: UnitPoint(x: 0.2, y: 1)))
                    SpringKeyframe(1, duration: 0.3, spring: Spring(response: 0.35, dampingRatio: 0.82))
                }
            }
        }
    }

    private func faceView(_ city: String) -> some View {
        DrumFace(city: city, isIncoming: city == drum.city, style: drum.style)
    }
}

private struct DrumFace: View {
    var city: String
    var isIncoming: Bool
    var style: OnboardingV3Drum.Style
    @Environment(\.drumProgress) private var progress

    var body: some View {
        let shown = isIncoming ? progress : 1 - progress
        switch style {
        case .roll:
            // Outgoing turns 0 to -90 degrees (up and away), incoming
            // +90 to 0 (up from below).
            let degrees = isIncoming ? 90 * (1 - progress) : -90 * progress
            let radians = degrees * .pi / 180
            OnboardingV3DrumLine.face(city)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .rotation3DEffect(.degrees(degrees), axis: (x: 1, y: 0, z: 0), anchor: .center,
                                  perspective: 0.45)
                .offset(y: OnboardingV3DrumFaces.radius * sin(radians))
                .blur(radius: min(2, 2 * abs(sin(radians))))
                .opacity(max(0, cos(radians)))
        case .fade, .still:
            OnboardingV3DrumLine.face(city)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .opacity(min(1, max(0, shown)))
        }
    }
}

private extension EnvironmentValues {
    @Entry var drumProgress: Double = 1
}

/// The welcome's sky: the generated raster (light and dark, Figma 568:1742 /
/// 568:1850) fading into the page, the two markers resting in its clouds,
/// cherry petals drifting through the light, and a faint scrim under the
/// status bar (`SkyBackdrop`). Decorative throughout; Reduce Motion holds it
/// still.
///
/// "Take a quick tour" lifts the cloud band away as the dive's clouds close.
struct OnboardingV3WelcomeSky: View {
    var isLeaving: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// The sky's height for a screen `width` wide: the frame's 402 × 600.
    static func height(width: CGFloat) -> CGFloat { SkyRaster.height(width: width) }

    var body: some View {
        GeometryReader { proxy in
            let height = Self.height(width: proxy.size.width)
            ZStack(alignment: .top) {
                Meadow.paper
                SkyBackdrop(markers: SkyMarkers.welcome(scheme), fade: SkyFade(top: 440, height: 170),
                            page: Meadow.paper, isStill: isStill, height: 610)
                    .offset(y: isLeaving && !reduceMotion ? -height * 0.35 : 0)
                    .scaleEffect(isLeaving && !reduceMotion ? 1.12 : 1, anchor: .top)
                    .animation(.easeIn(duration: OnboardingV3CameraDirector.coverDuration), value: isLeaving)
                LinearGradient(colors: [SkyMarkers.scrim(scheme), SkyMarkers.scrim(scheme).opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var isStill: Bool { reduceMotion || scenePhase != .active || isLeaving }
}
#endif
