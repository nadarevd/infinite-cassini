import SwiftUI

/// The tour: the app running full screen, with a claim over it and the controls
/// to move through it.
///
/// There is no phone drawn around the stage. A mock device inside a real one
/// makes every step a picture of the app; running it edge to edge makes the
/// claim the copy is already making — that this is yours — without saying it.
/// What the chrome needs in exchange is a scrim, because the copy now sits over
/// live map tiles and album art rather than paper.
struct OnboardingTourView: View {
    var onFinish: () -> Void
    var onSignIn: () -> Void

    @State private var director = TourDirector()
    /// Heights of the two blocks of chrome, measured where they are laid out —
    /// which is inside the safe area.
    @State private var topBlock: CGFloat = 0
    @State private var bottomBlock: CGFloat = 0
    /// The dots' own row. Apple's attribution is allowed to sit level with it,
    /// since the dots are centred and leave the left of that row empty.
    @State private var dotsBlock: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // The stage ignores the safe area, so what it has to keep clear
                // is the chrome *plus* the inset the chrome is sitting in.
                // Measuring only the blocks put the garden under the headline.
                TourStage(director: director,
                          topInset: geo.safeAreaInsets.top + topBlock,
                          bottomInset: geo.safeAreaInsets.bottom + bottomBlock,
                          attributionRelief: director.seedOpened ? 0 : dotsBlock)
                    .ignoresSafeArea()

                scrim
                controls(safeBottom: geo.safeAreaInsets.bottom)
            }
        }
        .background(Color.black.ignoresSafeArea())
        // Swipe as well as tap. The threshold is deliberately generous so it
        // can't fight the seed tap on the map.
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
        .onDisappear { director.reset() }
        // The globe's texture is nine map snapshots. Started on the opening
        // step they raced the live map for MapKit and it lost, so this waits
        // until the first map has had the network to itself — still two whole
        // steps before the globe is needed.
        .task(id: director.scene == .plant) {
            guard director.scene != .plant else { return }
            _ = await WorldTexture.load()
        }
    }

    // MARK: - Legibility

    /// The copy has to hold over whatever the stage is showing — daylight map
    /// tiles, a bright album cover — so it gets a ground of its own rather than
    /// depending on the content underneath staying dark.
    private var scrim: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0.82), .black.opacity(0.30), .clear],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 232)
            Spacer(minLength: 0)
            LinearGradient(colors: [.clear, .black.opacity(0.42), .black.opacity(0.85)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 260)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Controls

    private func controls(safeBottom: CGFloat) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Skip", action: onFinish)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .buttonStyle(.pressable)
                }
                .padding(.horizontal, Meadow.margin)

                headline
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
            }
            .padding(.top, 8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { topBlock = $0 }

            Spacer(minLength: 0)

            VStack(spacing: 0) {
                dots
                    .padding(.vertical, 14)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dotsBlock = $0 }

                // On the collect step the sheet *is* the control: the tour's own
                // button steps aside so that going on means picking the seed up.
                if director.seedOpened {
                    TourSeedSheet(seed: TourFixtures.hero, safeBottom: safeBottom) {
                        director.advance()
                    }
                    // The sheet lives in the chrome layer, outside the stage's
                    // forced dark scheme, but it still sits on a night map —
                    // so it has to carry that scheme itself.
                    .environment(\.colorScheme, .dark)
                    .ignoresSafeArea(edges: .bottom)
                    .transition(.move(edge: .bottom))
                } else {
                    MeadowPrimaryButton(
                        title: director.isLast ? "Create account" : "Next",
                        systemImage: director.isLast ? nil : "play.fill"
                    ) {
                        if director.isLast { onFinish() } else { director.advance() }
                    }
                    .padding(.horizontal, Meadow.margin)
                    .padding(.bottom, 14)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bottomBlock = $0 }
        }
    }

    private var headline: some View {
        InlineGlyphHeadline(leading: director.headline.leading,
                            accented: director.headline.accented,
                            trailing: director.headline.trailing,
                            tint: .white)
            .transition(.asymmetric(
                insertion: .opacity.animation(Meadow.Motion.enter(0.34).delay(0.18)),
                removal: .opacity.animation(Meadow.Motion.enter(0.16))))
            .id(director.headline.leading + director.headline.accented)
    }

    /// Tappable, not just an indicator. Four steps is few enough that jumping
    /// straight to one is useful, and a dot that looks like a control and is
    /// not one is worse than no dot at all.
    private var dots: some View {
        HStack(spacing: 7) {
            ForEach(TourDirector.Scene.allCases) { scene in
                let isCurrent = scene == director.scene
                Button { director.go(to: scene) } label: {
                    Capsule()
                        .fill(isCurrent ? Meadow.accent : Color.white.opacity(0.28))
                        .frame(width: isCurrent ? 26 : 8, height: 8)
                        // A 8pt dot is far under the 44pt minimum, so the
                        // target is padded out well past what is drawn.
                        .contentShape(.rect.inset(by: -12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Step \(scene.rawValue + 1) of \(TourDirector.Scene.allCases.count)")
                .accessibilityAddTraits(isCurrent ? [.isSelected, .isButton] : .isButton)
            }
        }
        .animation(Meadow.Motion.enter(0.25), value: director.scene)
    }
}
