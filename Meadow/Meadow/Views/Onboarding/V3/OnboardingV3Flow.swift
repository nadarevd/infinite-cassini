import SwiftUI

/// Onboarding v3: tour and account setup as one continuous flow over a
/// persistent world (`OnboardingV3World`). Phase 1 is the shell: the step
/// machine, the camera, the chrome and the transitions; each beat's own
/// interaction comes later.
struct OnboardingV3Flow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(OnboardingV3Flag.serifKey) private var serif = OnboardingV3Flow.defaultSerif
    @State private var machine = OnboardingV3Machine()
    @State private var director = OnboardingV3CameraDirector()
    /// "Log in" leaves v3 for the existing sign-in, which has no tour.
    @State private var showsLogIn = false
    @Namespace private var thread

    var body: some View {
        if showsLogIn {
            OnboardingFlow()
        } else {
            flow
        }
    }

    private var flow: some View {
        let step = machine.step
        return ZStack {
            OnboardingV3World(director: director, showsGlobe: step == .welcome)

            VStack(spacing: 0) {
                chrome(step)
                Spacer(minLength: 0)
                foreground(step)
                    .id(step)
                    .transition(stepTransition)
                OnboardingV3CTA(title: step.callToAction) { act(step) }
                    .padding(.horizontal, Meadow.margin)
                if step == .welcome {
                    welcomeActions.transition(.opacity)
                }
            }
            .padding(.bottom, Meadow.Space.l)
        }
        .gesture(backSwipe, including: step.allowsBack ? .all : .subviews)
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.5), value: machine)
        .sensoryFeedback(.impact(weight: .light), trigger: machine.step)
        .onChange(of: step) { _, step in director.go(to: step.shot, reduceMotion: reduceMotion) }
        #if DEBUG
        .task { await OnboardingV3Autopilot.run(self.$machine, director: director) }
        #endif
    }

    // MARK: - Chrome (fixed across beats)

    private func chrome(_ step: OnboardingV3Step) -> some View {
        HStack(spacing: Meadow.Space.m) {
            Button { machine.back() } label: {
                Image(systemName: "chevron.left").font(.headline)
                    .frame(width: 44, height: 44)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .opacity(step.allowsBack ? 1 : 0)
            .disabled(!step.allowsBack)
            .accessibilityLabel("Back")

            OnboardingV3Stem(progress: step.progress)
                .opacity(step == .welcome ? 0 : 1)

            Button("Skip") { machine.skip() }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).frame(height: 44)
                .glassEffect(.regular.interactive(), in: .capsule)
                .opacity(step.showsSkip ? 1 : 0)
                .disabled(!step.showsSkip)
        }
        .foregroundStyle(Meadow.ink)
        .padding(.horizontal, Meadow.Space.l)
    }

    // MARK: - Foreground (the only thing that changes)

    private func foreground(_ step: OnboardingV3Step) -> some View {
        VStack(spacing: Meadow.Space.m) {
            if step.holdsSeed {
                OnboardingV3Seed(cover: TourFixtures.globeCovers[0])
                    .scaleEffect(step == .song ? 1.8 : 1.3)
                    .matchedGeometryEffect(id: "seed", in: thread)
                    .padding(.bottom, Meadow.Space.xl)
            }
            Text(step.headline)
                .font(OnboardingV3Flag.headline(serif: serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(Meadow.ink)
            Text(step.subline)
                .font(Meadow.subhead)
                .multilineTextAlignment(.center)
                .foregroundStyle(Meadow.inkSecondary)
        }
        .padding(Meadow.Space.xl)
        .frame(maxWidth: .infinity)
        .glassEffect(.regular, in: .rect(cornerRadius: 32))
        .padding(.horizontal, Meadow.Space.l)
        .padding(.bottom, Meadow.Space.l)
    }

    private var welcomeActions: some View {
        VStack(spacing: Meadow.Space.s) {
            AppleSignInButton(onFinished: { machine.start(.apple) }, adaptsToScheme: true)
            Button("I have an account. Log in") { showsLogIn = true }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Meadow.link)
                .frame(height: 44)
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.top, Meadow.Space.s)
    }

    private var stepTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let edge: CGFloat = machine.direction == .forward ? 24 : -24
        return .asymmetric(insertion: AnyTransition(.blurReplace).combined(with: .offset(x: edge, y: 12)),
                           removal: AnyTransition(.blurReplace).combined(with: .offset(x: -edge, y: -12)))
    }

    private var backSwipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                guard value.startLocation.x < 40, value.translation.width > 80 else { return }
                machine.back()
            }
    }

    private func act(_ step: OnboardingV3Step) {
        if step == .welcome { machine.start(.tour) } else { machine.advance() }
    }

    private static var defaultSerif: Bool {
        ProcessInfo.processInfo.environment["MEADOW_ONBOARDING_FONT"] == "serif"
    }
}

extension OnboardingV3Step {
    /// The beats where the one seed is in the foreground; between them it
    /// travels by matched geometry.
    var holdsSeed: Bool { (2...5).contains(rawValue) || self == .account }
}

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
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        MeadowDarkButton(title: title, inverted: scheme == .dark, action: action)
            .contentTransition(.opacity)
    }
}
