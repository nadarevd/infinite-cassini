import SwiftUI

/// The sky of the dive: what the clouds close into on the way down from
/// the welcome's globe.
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

/// Space behind the welcome globe, the one starfield of the welcome: the
/// map is cut to the Earth's disc (`OnboardingV3World`), so none of
/// MapKit's own space or stars (which turned with its camera) shows. The
/// stars are drawn once, from fixed positions, and stay still: the globe is
/// what moves.
struct OnboardingV3Space: View {
    var body: some View {
        ZStack {
            Color.black
            Canvas { context, size in
                for star in Self.stars {
                    let rect = CGRect(x: star.across * size.width, y: star.down * size.height,
                                      width: star.size, height: star.size)
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(star.brightness)))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private struct Star { var across, down, size, brightness: Double }

    /// A fixed scatter (a small linear congruential sequence), so the sky
    /// is the same on every launch and in every screenshot.
    private static let stars: [Star] = {
        var seed: UInt64 = 0x5EED
        func next() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 33) / Double(UInt32.max >> 1)
        }
        return (0..<140).map { _ in
            Star(across: next(), down: next(), size: 0.8 + next() * 1.2, brightness: 0.3 + next() * 0.5)
        }
    }()
}

struct OnboardingV3SkyColours {
    var zenith: Color, horizon: Color, glow: Color, cloud: Color

    init(_ scheme: ColorScheme) {
        if scheme == .dark {
            zenith = Color(red: 0.05, green: 0.09, blue: 0.20)
            horizon = Color(red: 0.11, green: 0.17, blue: 0.32)
            glow = Color(red: 0.35, green: 0.50, blue: 0.80).opacity(0.35)
            // Moonlit cloud, light enough against the dusk to read as cloud
            // (at 0.24 it melted into a flat navy screen).
            cloud = Color(red: 0.40, green: 0.45, blue: 0.58)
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
    /// The seed the guest will find first, still a mystery, and where it
    /// stands on screen once the street is down behind the clouds.
    var seed: Seed?
    var landing: CGPoint?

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
        Cloud(across: 0.26, down: 0.42, width: 1.2, height: 0.5),
        // Smaller puffs over the banks, so the cover has shape and reads as
        // cloud rather than a flat wash.
        Cloud(across: -0.18, down: -0.08, width: 0.6, height: 0.3),
        Cloud(across: 0.22, down: 0.26, width: 0.7, height: 0.32),
        Cloud(across: 0.10, down: -0.36, width: 0.65, height: 0.3)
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
                        .blur(radius: cloud.width < 1 ? 22 : 36)
                        .offset(x: width * cloud.across + away, y: height * cloud.down)
                        .opacity(closed ? (cloud.width < 1 ? 0.8 : 0.95) : 0)
                }
            }
            .frame(width: width, height: height)
            // Over the clouds, not among them: the banks are wider than the
            // screen, so inside their stack the seed's position is measured
            // from a point left of the screen's edge and it lands wide.
            .overlay {
                // The seed the guest is about to find falls through the
                // clouds and lands on its own spot: as they part, the map's
                // marker stands exactly under it, and it fades into that.
                if let seed {
                    SeedMarkerView(seed: seed, visibility: .mystery)
                        .padding(MarkerGeometry.mapOverhang)
                        .position(rest(in: proxy.size))
                        .offset(y: dive == .idle && !reduceMotion ? -height * 0.7 : 0)
                        .opacity(dive == .idle ? 0 : 1)
                        .animation(seedAnimation, value: dive)
                        .animation(.smooth(duration: 0.5), value: landing)
                }
            }
            .animation(cloudAnimation, value: dive)
        }
        .ignoresSafeArea()
        .allowsHitTesting(dive != .idle)
        .accessibilityHidden(true)
    }

    /// The centre of the padded marker, so its anchor (the terminal) sits
    /// on `landing`; the middle of the screen until the street is down.
    private func rest(in size: CGSize) -> CGPoint {
        let pad = MarkerGeometry.mapOverhang
        let box = CGSize(width: MarkerGeometry.size.width + pad.leading + pad.trailing,
                         height: MarkerGeometry.size.height + pad.top + pad.bottom)
        let anchor = MarkerGeometry.mapAnchorUnit
        let point = landing ?? CGPoint(x: size.width / 2, y: size.height / 2)
        return CGPoint(x: point.x + (0.5 - anchor.x) * box.width, y: point.y + (0.5 - anchor.y) * box.height)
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
        case .revealing: nil
        case .idle: nil
        }
    }
}
