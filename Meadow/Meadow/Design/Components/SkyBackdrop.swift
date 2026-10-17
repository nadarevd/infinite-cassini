import SwiftUI

/// The generated sky (`WelcomeSky`, light and dark) with what lives in it:
/// the fade into the page, optional particles, cherry petals drifting along
/// the light, real markers resting in the clouds, anything else the screen
/// floats there (the Meadow+ rosette), and a wisp of cloud in front of each
/// so they sit in the cloud rather than on it.
///
/// Shared by the welcome (Figma 568:1741) and the Meadow+ paywalls (581:4091),
/// which crop the same raster at different heights. Every coordinate is in
/// the sky's own points: the raster is 402 × 600, scaled to the width.
/// Decorative throughout; Reduce Motion holds it still.
struct SkyBackdrop<Floating: View>: View {
    var markers: [SkyMarker]
    var fade: SkyFade
    var page: Color
    var particles: [SkyParticle] = []
    /// Extra wisps in front of `floating`.
    var wisps: [CGRect] = []
    /// Held still: Reduce Motion, background, or a beat that is leaving.
    var isStill = false
    /// How much of the sky is laid out (and drawn), from its top.
    var height: CGFloat = 610
    /// Drawn above the markers and under every wisp: (unit, time).
    @ViewBuilder var floating: (CGFloat, Double) -> Floating

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let unit = width / 402
            ZStack(alignment: .topLeading) {
                SkyRaster.image(width: width)
                LinearGradient(stops: [.init(color: page.opacity(0), location: 0),
                                       .init(color: page.opacity(0.85), location: fade.middle),
                                       .init(color: page, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(width: width, height: fade.height * unit)
                    .offset(y: fade.top * unit)
                // Below the fade the page is solid (the welcome's fade ends
                // where its sky does, so it draws nothing there).
                page.frame(width: width, height: max(0, height - fade.top - fade.height) * unit)
                    .offset(y: (fade.top + fade.height) * unit)
                if !particles.isEmpty { SkyParticles(particles: particles, unit: unit) }
                TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { context in
                    let time = isStill ? 0 : context.date.timeIntervalSinceReferenceDate
                    ZStack(alignment: .topLeading) {
                        SkyPetals(time: time, unit: unit)
                        ForEach(markers.indices, id: \.self) { index in
                            marker(markers[index], time: time, unit: unit)
                        }
                        floating(unit, time)
                    }
                }
                ForEach(Array((markers.map(\.wisp) + wisps).enumerated()), id: \.offset) { _, rect in
                    SkyRaster.wisp(rect, unit: unit, width: width)
                }
            }
            .frame(width: width, height: height * unit, alignment: .topLeading)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A real marker at 0.8, tilted, bobbing ±2 pt over 6 s.
    private func marker(_ spot: SkyMarker, time: Double, unit: CGFloat) -> some View {
        let bob = 2 * sin(time * 2 * .pi / 6 + spot.phase)
        return MarkerView(skin: spot.skin, shape: .circle, state: MarkerState(), isSelected: false) {
            Image(spot.artwork).resizable().scaledToFill()
        }
        .scaleEffect(0.8 * unit)
        .rotationEffect(.degrees(spot.tilt))
        .opacity(spot.opacity)
        .position(x: spot.centre.x * unit, y: spot.centre.y * unit + bob)
    }
}

/// The welcome sky raster, and copies of it used as wisps.
enum SkyRaster {
    /// The sky's height for a screen `width` wide: the frame's 402 × 600.
    static func height(width: CGFloat) -> CGFloat { width * 600 / 402 }

    static func image(width: CGFloat) -> some View {
        Image("WelcomeSky").resizable().scaledToFill()
            .frame(width: width, height: height(width: width)).clipped()
    }

    /// A copy of the sky over `rect` (sky points), faded in from the top.
    static func wisp(_ rect: CGRect, unit: CGFloat, width: CGFloat) -> some View {
        image(width: width)
            .mask(alignment: .topLeading) {
                LinearGradient(stops: [.init(color: .clear, location: 0),
                                       .init(color: .black, location: 0.45),
                                       .init(color: .black, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(width: rect.width * unit, height: rect.height * unit)
                    .offset(x: rect.minX * unit, y: rect.minY * unit)
            }
    }
}

/// A marker resting in the sky, in sky points.
struct SkyMarker {
    var skin: MarkerSkin
    var artwork: String
    var centre: CGPoint
    var tilt: Double
    var wisp: CGRect
    var phase: Double
    var opacity: Double = 0.95
}

/// The sky fading into the page, in sky points.
struct SkyFade {
    /// Where the fade starts, its height, and how far down it is 85%.
    var top: CGFloat
    var height: CGFloat
    var middle: Double = 0.6
}

extension SkyBackdrop where Floating == EmptyView {
    init(markers: [SkyMarker], fade: SkyFade, page: Color, isStill: Bool, height: CGFloat) {
        self.init(markers: markers, fade: fade, page: page, isStill: isStill, height: height) { _, _ in EmptyView() }
    }
}

/// The two markers resting in the clouds, where each frame puts them. The
/// welcome's light and dark skies were drawn with their clouds in different
/// places; the paywalls use one placement for both.
enum SkyMarkers {
    static func welcome(_ scheme: ColorScheme) -> [SkyMarker] {
        let dark = scheme == .dark
        return [
            .init(skin: .eldertree, artwork: "WelcomeArtEldertree",
                  centre: CGPoint(x: 80.7, y: dark ? 282.8 : 271.5), tilt: -8,
                  wisp: CGRect(x: 38, y: dark ? 274 : 268, width: 90, height: 60), phase: 0),
            .init(skin: .cherryBlossom, artwork: "WelcomeArtCherry",
                  centre: CGPoint(x: dark ? 322.3 : 315.8, y: dark ? 290.5 : 310.5), tilt: 7,
                  wisp: CGRect(x: 280, y: dark ? 284 : 304, width: 90, height: 60), phase: 1.3)
        ]
    }

    /// Paywall v2 (581:4092 / 581:4248), in sky points (the frame's + 110).
    static func paywall(_ scheme: ColorScheme) -> [SkyMarker] {
        let opacity = scheme == .dark ? 0.92 : 0.95
        return [
            .init(skin: .eldertree, artwork: "WelcomeArtEldertree",
                  centre: CGPoint(x: 70.7, y: 217.5), tilt: -8,
                  wisp: CGRect(x: 30, y: 214, width: 90, height: 60), phase: 0, opacity: opacity),
            .init(skin: .cherryBlossom, artwork: "WelcomeArtCherry",
                  centre: CGPoint(x: 331.8, y: 246.5), tilt: 7,
                  wisp: CGRect(x: 298, y: 238, width: 90, height: 60), phase: 1.3, opacity: opacity)
        ]
    }

    /// Deep blue at 22% (light) or 35% (dark) under the status bar.
    static func scrim(_ scheme: ColorScheme) -> Color {
        Color(red: 13 / 255, green: 26 / 255, blue: 64 / 255).opacity(scheme == .dark ? 0.35 : 0.22)
    }
}

/// One mote of light in the paywall sky (Figma "Particles"), in sky points.
struct SkyParticle {
    var across, down, radius, opacity: Double
    var soft = false
}

extension SkyParticle {
    /// The frames' particle layers (581:4095 light, 581:4251 dark).
    static func paywall(_ scheme: ColorScheme) -> [SkyParticle] {
        let motes = scheme == .dark ? dark : light
        return motes.map { SkyParticle(across: $0[0], down: $0[1], radius: $0[2], opacity: $0[3], soft: $0[4] > 0) }
    }

    /// Across, down, radius, opacity, and 1 for the softly blurred ones.
    private static let light: [[Double]] = [
        [189.1, 267.4, 1.92, 0.71, 1], [342.6, 218.1, 1.49, 0.51, 0], [203.5, 132.6, 1.42, 0.76, 0],
        [285.6, 141.0, 1.08, 0.44, 0], [303.5, 256.3, 1.62, 0.55, 1], [183.5, 315.2, 0.91, 0.61, 0],
        [300.3, 106.5, 1.60, 0.47, 0], [352.1, 122.4, 1.38, 0.54, 0], [150.4, 273.1, 2.01, 0.90, 1],
        [389.2, 382.2, 1.27, 0.23, 0], [266.2, 182.2, 0.92, 0.55, 0], [43.3, 67.7, 0.98, 0.72, 0],
        [277.7, 258.5, 0.78, 0.63, 0], [234.8, 160.5, 2.23, 0.65, 1], [285.4, 65.9, 0.90, 0.83, 0],
        [34.5, 98.4, 1.00, 0.37, 0], [186.6, 389.8, 0.75, 0.24, 0], [278.3, 117.1, 1.12, 0.89, 0],
        [170.7, 134.5, 2.05, 0.63, 1], [122.8, 254.9, 0.96, 0.58, 0], [99.8, 311.4, 1.86, 0.91, 1],
        [49.0, 173.0, 1.13, 0.89, 0], [86.3, 323.7, 1.41, 0.92, 0], [309.0, 77.2, 0.96, 0.64, 0],
        [91.9, 352.4, 1.99, 0.46, 0]
    ]
    private static let dark: [[Double]] = [
        [121.2, 87.9, 1.05, 0.49, 0], [157.8, 173.9, 1.42, 0.38, 0], [295.9, 303.8, 1.19, 0.48, 0],
        [145.8, 315.5, 0.78, 0.68, 0], [326.5, 396.7, 2.08, 0.68, 0], [14.6, 398.3, 1.22, 0.33, 0],
        [257.0, 287.5, 1.52, 0.88, 0], [118.6, 266.6, 1.36, 0.67, 0], [284.6, 249.5, 1.09, 0.80, 0],
        [218.3, 162.2, 2.24, 0.80, 1], [74.1, 221.6, 1.12, 0.94, 0], [132.8, 112.9, 2.16, 0.92, 1],
        [75.3, 332.1, 2.23, 0.82, 1], [148.6, 107.5, 1.49, 0.64, 0], [186.7, 322.9, 1.68, 0.82, 1],
        [93.9, 170.0, 1.01, 0.76, 0], [208.5, 237.2, 1.96, 0.80, 1], [315.7, 255.4, 2.13, 0.90, 1],
        [384.4, 221.6, 1.54, 0.35, 0], [90.2, 110.3, 1.89, 0.77, 1], [148.8, 129.5, 1.25, 0.43, 0],
        [260.5, 65.9, 0.89, 0.79, 0], [198.6, 366.8, 1.49, 0.22, 0], [164.6, 50.7, 2.06, 0.72, 1],
        [211.5, 102.6, 1.18, 0.80, 0], [336.4, 135.7, 0.88, 0.42, 0], [30.3, 57.1, 0.98, 0.65, 0],
        [103.8, 174.6, 1.91, 0.79, 1], [371.2, 201.3, 1.04, 0.51, 0], [201.8, 123.2, 1.10, 0.55, 0]
    ]
}

private struct SkyParticles: View {
    var particles: [SkyParticle]
    var unit: CGFloat

    var body: some View {
        Canvas { context, _ in
            for mote in particles {
                let radius = mote.radius * unit
                let rect = CGRect(x: mote.across * unit - radius, y: mote.down * unit - radius,
                                  width: 2 * radius, height: 2 * radius)
                var layer = context
                if mote.soft { layer.addFilter(.blur(radius: 0.6 * unit)) }
                layer.fill(Path(ellipseIn: rect), with: .color(.white.opacity(mote.opacity)))
            }
        }
    }
}

/// Five cherry petals (the marker system's `FallingPetal`) drifting down
/// along the light rays, slowly turning. Positions from the frames at time 0.
struct SkyPetals: View {
    var time: Double
    var unit: CGFloat

    private struct Petal { var across, down, size, turn: Double }

    private static let petals = [
        Petal(across: 256, down: 126, size: 16, turn: 20), Petal(across: 311, down: 176, size: 12, turn: -14),
        Petal(across: 221, down: 203, size: 15, turn: 11), Petal(across: 358, down: 101, size: 11, turn: -24),
        Petal(across: 276, down: 234, size: 13, turn: 17)
    ]
    /// Points a second, down and to the left along the rays (about 30° below
    /// horizontal), and how far one goes before it comes round again.
    static let speed = 7.0
    static let loop = 90.0

    var body: some View {
        Canvas { context, _ in
            guard let petal = context.resolveSymbol(id: 0) else { return }
            for (index, spec) in Self.petals.enumerated() {
                // At time 0 (and held still) each petal is where the frame drew it.
                let moving = (time * Self.speed + Self.loop / 2 + Double(index) * 23)
                    .truncatingRemainder(dividingBy: Self.loop)
                let travel = time == 0 ? Self.loop / 2 : moving
                // In and out softly at each end of the loop.
                let fade = min(1, min(travel, Self.loop - travel) / 15)
                let along = travel - Self.loop / 2
                let centre = CGPoint(x: (spec.across - along * cos(.pi / 6)) * unit,
                                     y: (spec.down + along * sin(.pi / 6)) * unit)
                var layer = context
                layer.opacity = fade
                layer.translateBy(x: centre.x, y: centre.y)
                layer.rotate(by: .degrees(spec.turn * time + Double(index) * 40))
                let size = spec.size * unit
                layer.scaleBy(x: size / 6.5, y: size / 6.5)
                layer.draw(petal, at: .zero)
            }
        } symbols: {
            Image("FallingPetal").resizable().frame(width: 5.5, height: 6.5).tag(0)
        }
    }
}
