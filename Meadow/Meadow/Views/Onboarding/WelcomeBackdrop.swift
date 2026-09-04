import SwiftUI

/// The welcome backdrop: the design's blurred colour field, with its grid on top.
///
/// The field is a bake of the design's own SVG rather than shapes redrawn here.
/// That SVG is ten shapes inside ONE group under a single
/// `feGaussianBlur stdDeviation="67.35"`, and this 440×956 frame is a window
/// onto the middle of its 1612×2413 canvas — so the blur's edge fade happens
/// far off-screen and the colour runs off all four sides.
///
/// Tracing it into `Path`s was measurably wrong: SwiftUI's `.blur(radius:)` is
/// not SVG's `stdDeviation` (the closest match is about half it), and Xcode's
/// asset-catalog SVG renderer drops filters entirely. Baking is exact, and it
/// takes a full-screen 67pt blur off the first screen anyone ever sees.
/// `DesignSources/welcome-backdrop/` holds the SVGs and how to re-bake.
///
/// The grid stays vector: hairlines have to stay crisp at any scale.
struct WelcomeBackdrop: View {
    /// The design's artboard. Everything below is authored in these units.
    private static let design = CGSize(width: 440, height: 956)

    var body: some View {
        GeometryReader { geo in
            // Aspect-fill so no edge is ever short of paint.
            let scale = max(geo.size.width / Self.design.width,
                            geo.size.height / Self.design.height)

            ZStack {
                Image("WelcomeField")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                grid
            }
            .frame(width: Self.design.width, height: Self.design.height)
            .scaleEffect(scale, anchor: .center)
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// `lines.svg`, drawn live. Its artboard is 472 wide against the field's
    /// 440, so the whole thing sits 16pt to the left of the frame.
    private var grid: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.22), lineWidth: 1)
                .frame(width: 471, height: 471).position(x: 220, y: 679)
            Circle().stroke(.white.opacity(0.22), lineWidth: 1)
                .frame(width: 471, height: 471).position(x: 220, y: 276)

            ForEach([153.5, 287.5], id: \.self) { x in
                Rectangle().fill(.white.opacity(0.22))
                    .frame(width: 1, height: Self.design.height)
                    .position(x: x, y: Self.design.height / 2)
            }
            ForEach([121.5, 723.5, 826.5, 835.5], id: \.self) { y in
                Rectangle().fill(.white.opacity(0.22))
                    .frame(width: Self.design.width, height: 1)
                    .position(x: Self.design.width / 2, y: y)
            }
        }
    }
}
