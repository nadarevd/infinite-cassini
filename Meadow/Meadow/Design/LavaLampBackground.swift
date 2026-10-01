import SwiftUI

/// Every knob for the now-playing colour wash, in one place so it can be tuned
/// by eye without hunting through the player.
enum NowPlayingWash {
    /// How strongly the cover's colours show, 0…1. Figma drew 0.6; raised
    /// because 0.6 under the dimming layer read as grey on real covers.
    static let opacity: Double = 0.75
    /// Black laid over the wash to keep white type legible, 0…1. Lower is more
    /// vivid; much under 0.25 and pale covers start to fight the text.
    static let dimming: Double = 0.05
    /// Drift speed multiplier. 1 is the original 11–19 s periods; 2 is twice
    /// as fast.
    static let speed: Double = 2.4
    /// How far each blob wanders, in unit coordinates. Past about 0.15 the
    /// mesh can fold over itself.
    static let innerAmplitude: Double = 0.13
    static let edgeAmplitude: Double = 0.06
}

/// A slow, soft wash of a cover's colours, like a macOS wallpaper left running.
///
/// A 4×4 mesh gradient whose inner points wander on long sines. Every point has
/// its own period (11 to 19 seconds, divided by `NowPlayingWash.speed`) and phase, so the blobs never line up and
/// the loop never visibly repeats; at that pace it reads as the colour breathing
/// rather than as an animation. Corners stay pinned and edge points only slide
/// along their edge, so the mesh always covers its frame and never folds.
///
/// It stands still for Reduce Motion and Low Power Mode, and whenever the caller
/// says it is not on screen: a gradient nobody is looking at should not cost a
/// frame.
struct LavaLampBackground: View {
    var palette: ArtworkPalette
    var isAnimating: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    /// Time spent paused so far, taken off the clock so the drift resumes
    /// where it stopped rather than jumping to where it would have been.
    @State private var pausedTotal: TimeInterval = 0
    @State private var pausedAt: Date?

    private var paused: Bool { !isAnimating || reduceMotion || lowPower }

    var body: some View {
        // 30fps is plenty: even on a full-width panel the fastest point moves
        // under a point per frame, and it keeps the mesh off the display's full refresh rate.
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
            // Reduce Motion gets the resting layout rather than wherever the
            // drift happened to stop, so the picture is the same every time.
            let clock = (pausedAt ?? timeline.date).timeIntervalSinceReferenceDate - pausedTotal
            let time = reduceMotion ? 0 : clock * NowPlayingWash.speed
            MeshGradient(
                width: 4, height: 4,
                points: Self.points(at: time),
                colors: colors,
                smoothsColors: true)
        }
        .animation(.easeInOut(duration: 0.6), value: palette)
        .onChange(of: paused, initial: true) { _, isPaused in
            if isPaused {
                if pausedAt == nil { pausedAt = .now }
            } else if let start = pausedAt {
                pausedTotal += Date.now.timeIntervalSince(start)
                pausedAt = nil
            }
        }
        .task {
            // Posted on an arbitrary thread; the task hops back to the main
            // actor for each one, so the state write is safe.
            for await _ in NotificationCenter.default.notifications(named: .NSProcessInfoPowerStateDidChange) {
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Colours

    /// The palette spread over the twelve non-corner points, with the darker
    /// `dominant` in the corners.
    ///
    /// The order walks the palette so neighbouring points rarely share a
    /// colour: the strongest colour sits in the middle four, where it is seen
    /// most, and the rest ring it.
    private var colors: [Color] {
        let source = palette.colors.isEmpty ? ArtworkPalette.fallback.colors : palette.colors
        func pick(_ index: Int) -> Color { source[index % source.count] }
        let corner = palette.dominant
        return [
            corner,  pick(1), pick(2), corner,
            pick(3), pick(0), pick(4), pick(1),
            pick(2), pick(4), pick(0), pick(3),
            corner,  pick(3), pick(1), corner,
        ]
    }

    // MARK: - Motion

    /// How far an inner point strays from its resting place, in unit
    /// coordinates. Inner points rest a third apart, so two neighbours at full
    /// stretch towards each other still leave a gap and the mesh cannot fold.
    private static var innerAmplitude: Double { NowPlayingWash.innerAmplitude }
    /// Edge points move less: they have only one direction to go, and a big
    /// slide along the edge reads as the frame itself shifting.
    private static var edgeAmplitude: Double { NowPlayingWash.edgeAmplitude }

    /// Periods in seconds, one per axis per point. Picked by hand from 11–19 so
    /// no two share a period and none is a simple multiple of another; that is
    /// what stops the pattern from ever settling into a visible loop.
    private static let periods: [(x: Double, y: Double)] = [
        (0, 0), (13.0, 0), (17.0, 0), (0, 0),
        (0, 14.0), (11.0, 16.5), (18.5, 12.5), (0, 15.5),
        (0, 12.0), (15.0, 19.0), (13.5, 11.5), (0, 17.5),
        (0, 0), (16.0, 0), (14.5, 0), (0, 0),
    ]

    static func points(at time: TimeInterval) -> [SIMD2<Float>] {
        (0..<16).map { index in
            let column = index % 4, row = index / 4
            let rest = SIMD2(Double(column) / 3, Double(row) / 3)
            let onVerticalEdge = column == 0 || column == 3
            let onHorizontalEdge = row == 0 || row == 3

            // A fixed, different starting phase per point, so they do not all
            // leave from the middle of their swing together.
            let phase = Double(index) * 2.399
            func swing(_ period: Double) -> Double {
                period > 0 ? sin(2 * .pi * time / period + phase) : 0
            }

            let period = periods[index]
            var offset = SIMD2<Double>(0, 0)
            switch (onVerticalEdge, onHorizontalEdge) {
            case (true, true):
                break
            case (false, true):
                offset.x = swing(period.x) * edgeAmplitude
            case (true, false):
                offset.y = swing(period.y) * edgeAmplitude
            case (false, false):
                offset = SIMD2(swing(period.x), swing(period.y)) * innerAmplitude
            }
            let point = rest + offset
            return SIMD2(Float(point.x), Float(point.y))
        }
    }
}

/// Steps through a few hand-made palettes, full screen and as the player
/// uses it (60% under a 60% black scrim).
private struct LavaLampGallery: View {
    @State private var index = 0

    let palettes: [(name: String, palette: ArtworkPalette)] = [
        ("Fallback", .fallback),
        ("Warm pop", ArtworkPalette(
            colors: [Color(red: 0.93, green: 0.45, blue: 0.55), Color(red: 0.98, green: 0.66, blue: 0.40),
                     Color(red: 0.80, green: 0.36, blue: 0.70), Color(red: 0.96, green: 0.52, blue: 0.36),
                     Color(red: 0.62, green: 0.40, blue: 0.82)],
            dominant: Color(red: 0.50, green: 0.18, blue: 0.30))),
        ("Night drive", ArtworkPalette(
            colors: [Color(red: 0.20, green: 0.32, blue: 0.72), Color(red: 0.52, green: 0.24, blue: 0.66),
                     Color(red: 0.14, green: 0.48, blue: 0.70), Color(red: 0.34, green: 0.30, blue: 0.56)],
            dominant: Color(red: 0.08, green: 0.10, blue: 0.28))),
        ("Monochrome", ArtworkPalette(
            colors: [Color(red: 0.41, green: 0.54, blue: 0.45), Color(red: 0.45, green: 0.63, blue: 0.59),
                     Color(red: 0.39, green: 0.45, blue: 0.33), Color(red: 0.33, green: 0.50, blue: 0.52)],
            dominant: Color(red: 0.24, green: 0.34, blue: 0.28))),
    ]

    var body: some View {
        let current = palettes[index]
        ZStack(alignment: .bottom) {
            LavaLampBackground(palette: current.palette)
                .ignoresSafeArea()

            // How the player uses it: at 60% under a 60% black scrim.
            ZStack {
                LavaLampBackground(palette: current.palette).opacity(0.6)
                Color.black.opacity(0.6)
            }
            .clipShape(.rect(cornerRadius: 20))
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(current.name).font(.headline)
                    Text("Tap to change palette").font(.subheadline).opacity(0.5)
                }
                .foregroundStyle(.white)
                .padding(20)
            }
            .frame(height: 186)
            .padding(16)
        }
        .onTapGesture { index = (index + 1) % palettes.count }
    }
}

#Preview("Palettes") {
    LavaLampGallery()
}
