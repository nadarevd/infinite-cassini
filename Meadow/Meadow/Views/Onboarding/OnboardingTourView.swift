import SwiftUI

/// The tour: a claim, the app actually running inside a phone, and a second
/// claim underneath — the layout from the Figma, with a live stage where the
/// mockup image used to be.
struct OnboardingTourView: View {
    var onFinish: () -> Void
    var onSignIn: () -> Void

    @State private var director = TourDirector()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip", action: onFinish)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Meadow.inkSecondary)
                    .buttonStyle(.pressable)
            }
            .padding(.horizontal, Meadow.margin)
            .padding(.top, 8)

            headline
                .padding(.horizontal, 20)
                .padding(.top, 4)

            TourStage(director: director)
                // Near full width, as the updated design has it. The phone
                // takes every point the rest of the screen doesn't need.
                .padding(.horizontal, 14)
                .padding(.top, 18)
                .frame(maxHeight: .infinity)

            dots.padding(.vertical, 12)

            MeadowPrimaryButton(
                title: director.isLast ? "Create account" : "Next",
                systemImage: director.isLast ? nil : "play.fill"
            ) {
                if director.isLast { onFinish() } else { director.advance() }
            }
            .padding(.horizontal, Meadow.margin)
            .padding(.bottom, 14)
        }
        .background(Meadow.paper.ignoresSafeArea())
        // Swipe as well as tap. The threshold is deliberately generous so it
        // can't fight the seed tap inside the phone.
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    if value.translation.width < -50 {
                        if director.isLast { onFinish() } else { director.advance() }
                    } else if value.translation.width > 50 {
                        director.retreat()
                    }
                })
        .animation(Meadow.Motion.move(0.34), value: director.scene)
        .animation(Meadow.Motion.enter(0.3), value: director.seedOpened)
        .onDisappear { director.reset() }
        // The closing scene's globe needs nine map snapshots stitched into a
        // texture. Started here, it is ready long before anyone gets there.
        .task { _ = await WorldTexture.load(cities: TourFixtures.worldCities) }
    }

    private var headline: some View {
        InlineGlyphHeadline(leading: director.headline.leading,
                            accented: director.headline.accented,
                            trailing: director.headline.trailing)
            .transition(.opacity)
            .id(director.headline.leading + director.headline.accented)
    }

    private var dots: some View {
        HStack(spacing: 7) {
            ForEach(TourDirector.Scene.allCases) { scene in
                Capsule()
                    .fill(scene == director.scene ? Meadow.accent : Meadow.progressTrack)
                    .frame(width: scene == director.scene ? 26 : 8, height: 8)
            }
        }
        .animation(Meadow.Motion.enter(0.25), value: director.scene)
        .accessibilityHidden(true)
    }
}
