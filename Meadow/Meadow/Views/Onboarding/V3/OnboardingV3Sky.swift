import SwiftUI

/// The sky behind the welcome globe, and the clouds of the dive.
///
/// It replaced a fisheye Metal sky (the site's hero) that drew a rainbow noon
/// in light mode and a starry night in dark mode: next to a daylit globe and
/// a day or night map, the two never looked like the same place, and the
/// clouds pulled the eye from the globe. This is one calm treatment in both
/// appearances: high air fading down into the page. Light mode is a clear
/// noon blue, dark mode the same blue at dusk; the globe is lit the same in
/// both, so it reads as the Earth seen from high up either way.
struct OnboardingV3Sky: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let colours = OnboardingV3SkyColours(scheme)
        ZStack {
            LinearGradient(stops: [.init(color: colours.zenith, location: 0),
                                   .init(color: colours.horizon, location: 0.55),
                                   .init(color: Meadow.paper, location: 0.9)],
                           startPoint: .top, endPoint: .bottom)
            // The air glows a little around the globe.
            RadialGradient(colors: [colours.glow, colours.glow.opacity(0)], center: UnitPoint(x: 0.5, y: 0.3),
                           startRadius: 0, endRadius: 320)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct OnboardingV3SkyColours {
    var zenith: Color, horizon: Color, glow: Color, cloud: Color

    init(_ scheme: ColorScheme) {
        if scheme == .dark {
            zenith = Color(red: 0.05, green: 0.09, blue: 0.20)
            horizon = Color(red: 0.11, green: 0.17, blue: 0.32)
            glow = Color(red: 0.35, green: 0.50, blue: 0.80).opacity(0.35)
            cloud = Color(red: 0.24, green: 0.29, blue: 0.42)
        } else {
            zenith = Color(red: 0.47, green: 0.71, blue: 0.95)
            horizon = Color(red: 0.80, green: 0.90, blue: 0.99)
            glow = Color.white.opacity(0.55)
            cloud = Color.white
        }
    }
}

/// The dive from the welcome globe to the street: clouds close over the
/// globe, a seed falls through them, and they part over the street the
/// camera was put down at while they were closed. Drawn over the map; the
/// map underneath is never seen loading.
struct OnboardingV3DiveVeil: View {
    var dive: OnboardingV3CameraDirector.Dive

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A cloud bank: where it rests when closed (across in shares of the screen
    /// width, down of its height) and its size (in shares of the width).
    private struct Cloud { var across: Double, down: Double, width: Double, height: Double }

    private static let clouds = [
        Cloud(across: -0.32, down: -0.30, width: 1.3, height: 0.55),
        Cloud(across: 0.34, down: -0.18, width: 1.2, height: 0.5),
        Cloud(across: -0.28, down: 0.02, width: 1.4, height: 0.6),
        Cloud(across: 0.30, down: 0.16, width: 1.3, height: 0.55),
        Cloud(across: -0.20, down: 0.34, width: 1.4, height: 0.6),
        Cloud(across: 0.26, down: 0.42, width: 1.2, height: 0.5)
    ]

    var body: some View {
        let closed = dive == .covering
        let colours = OnboardingV3SkyColours(scheme)
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height
            ZStack {
                OnboardingV3Sky().opacity(closed ? 1 : 0)
                ForEach(Self.clouds.indices, id: \.self) { index in
                    let cloud = Self.clouds[index]
                    let away = closed || reduceMotion ? 0 : (cloud.across < 0 ? -1.0 : 1.0) * width * 1.1
                    Ellipse()
                        .fill(colours.cloud)
                        .frame(width: width * cloud.width, height: width * cloud.height)
                        .blur(radius: 36)
                        .offset(x: width * cloud.across + away, y: height * cloud.down)
                        .opacity(closed ? 0.95 : 0)
                }
                // The seed falls from the sky to where the street's seeds stand.
                OnboardingV3Seed(cover: TourFixtures.globeCovers[0])
                    .offset(y: seedOffset(height))
                    .scaleEffect(dive == .revealing ? 0.6 : 1)
                    .opacity(closed ? 1 : 0)
                    .animation(seedAnimation, value: dive)
            }
            .frame(width: width, height: height)
            .animation(cloudAnimation, value: dive)
        }
        .ignoresSafeArea()
        .allowsHitTesting(dive != .idle)
        .accessibilityHidden(true)
    }

    private func seedOffset(_ height: CGFloat) -> CGFloat {
        switch dive {
        case .covering, .revealing: -MarkerGeometry.size.height / 2
        case .idle: reduceMotion ? 0 : -height * 0.6
        }
    }

    private var cloudAnimation: Animation? {
        switch dive {
        case .covering: .easeInOut(duration: OnboardingV3CameraDirector.coverDuration)
        case .revealing: .easeInOut(duration: OnboardingV3CameraDirector.revealDuration)
        case .idle: nil
        }
    }

    private var seedAnimation: Animation? {
        switch dive {
        case .covering where reduceMotion: .easeIn(duration: 0.4).delay(0.4)
        case .covering: .spring(duration: 0.9, bounce: 0.35).delay(0.5)
        case .revealing: .easeIn(duration: 0.45)
        case .idle: nil
        }
    }
}
