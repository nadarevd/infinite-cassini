import SwiftUI
import CoreLocation

/// The hand-off: the last screen of setup and the first of the app.
///
/// Full bleed, and not on the scaffold the rest of the funnel uses. That is the
/// point of it — every step before this one is a form on paper, and this one is
/// the app, so the frame falls away here rather than at some invisible moment
/// after the last tap. It matches the tour's closing scene deliberately: the
/// same globe, ending where the tour promised it would.
///
/// Start wandering takes the seeds away and falls out of orbit onto wherever
/// you are standing, so the app does not cut to the map — it arrives there.
struct SignupLaunchView: View {
    let onBack: () -> Void
    let onContinue: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var isLaunching = false

    /// How long the fall lasts before the map takes over. Long enough to read
    /// as travel, short enough that nobody waits through it twice.
    private static let descent: Double = 1.25

    /// Somewhere with seeds on it, for the case where location was declined —
    /// the fall should still land somewhere rather than nowhere.
    private static let fallbackFocus = CLLocationCoordinate2D(latitude: 43.6426, longitude: -79.3871)

    var body: some View {
        ZStack {
            TourGlobeStage(
                seeds: isLaunching ? [] : TourFixtures.worldSeeds,
                isSpinning: !reduceMotion && scenePhase == .active && !isLaunching,
                focus: isLaunching ? (model.location.currentCoordinate ?? Self.fallbackFocus) : nil,
                descent: Self.descent)
                .ignoresSafeArea()
                .accessibilityElement()
                .accessibilityLabel(isLaunching
                    ? "Arriving at your location."
                    : "A slowly rotating globe with songs planted in cities on every continent.")

            scrim
            controls
        }
        .background(Color.black.ignoresSafeArea())
    }

    /// The copy sits over a live starfield, so it carries its own ground.
    private var scrim: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0.82), .black.opacity(0.3), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 300)
            Spacer(minLength: 0)
            LinearGradient(colors: [.clear, .black.opacity(0.45), .black.opacity(0.88)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 240)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var controls: some View {
        VStack(spacing: 0) {
            header
            question
            Spacer(minLength: 0)
            footer
        }
    }

    private var header: some View {
        ZStack {
            MeadowMark(height: 26, tint: .white)
            HStack {
                if !isLaunching {
                    Button(action: onBack) {
                        Image(systemName: "arrow.left")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(.white.opacity(0.14), in: Circle())
                            .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 1))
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
        .opacity(isLaunching ? 0 : 1)
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(OnboardingStep.launch.title)
                .font(Meadow.headline(30))
                .tracking(Meadow.tracking(forSize: 30))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let subtitle = OnboardingStep.launch.subtitle {
                Text(subtitle)
                    .font(Meadow.subhead)
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Meadow.margin)
        .padding(.top, 20)
        .opacity(isLaunching ? 0 : 1)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            MeadowStepProgress(count: OnboardingStep.order.count,
                               index: OnboardingStep.launch.index)
                .padding(.vertical, Meadow.Space.xs)

            MeadowPrimaryButton(title: OnboardingStep.launch.continueLabel,
                                isEnabled: !isLaunching,
                                isBusy: isLaunching,
                                action: launch)
                .accessibilityIdentifier("signup.continue")
        }
        .padding(.horizontal, Meadow.margin)
        .padding(.bottom, 14)
        .opacity(isLaunching ? 0 : 1)
    }

    private func launch() {
        guard !isLaunching else { return }
        withAnimation(reduceMotion ? nil : Meadow.Motion.move(0.5)) { isLaunching = true }
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.2 : Self.descent))
            onContinue()
        }
    }
}
