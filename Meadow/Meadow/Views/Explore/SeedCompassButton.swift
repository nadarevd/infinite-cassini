import SwiftUI

/// The map's live heading, written by the map on every frame of a rotation
/// and read only by the compass needle, so turning the map re-renders the
/// needle and nothing else.
@MainActor @Observable
final class MapLiveCamera {
    /// Degrees east of north the map's up points. Updated past 2° only
    /// (board 03): finer changes are invisible on a 44 pt needle.
    var heading: Double = 0
    /// When the camera last moved. Read by the rustle when a gust is due,
    /// never in a body, so it is not tracked.
    @ObservationIgnored var movedAt = Date.distantPast

    func cameraMoved(heading newHeading: Double) {
        movedAt = .now
        if abs(SeedCompass.unwrapped(newHeading, from: heading) - heading) > 2 { heading = newHeading }
    }

    func cameraSettled(heading newHeading: Double) {
        movedAt = .now
        if heading != newHeading { heading = newHeading }
    }

    var isSettled: Bool { Date.now.timeIntervalSince(movedAt) >= Rustle.settleTime }
}

/// Figma `Map/Seed Compass v2` (461:262): a 44 pt glass circle, like Locate,
/// whose green tip points at the nearest seed and whose centre says how far.
struct SeedCompassButton: View {
    var state: SeedCompass.State
    var camera: MapLiveCamera
    var action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let speech = SeedCompass.speech(for: state)
        Button(action: action) {
            ZStack {
                needle
                centre
            }
            .frame(width: 44, height: 44)
            .contentShape(.circle)
        }
        .buttonStyle(CompassPressStyle())
        .glassEffect(isInRange ? .regular.tint(Color.accentColor).interactive() : .regular.interactive(), in: .circle)
        .animation(Meadow.Motion.enter(0.24), value: isInRange)
        .sensoryFeedback(.success, trigger: inRangeSeedID) { _, new in new != nil }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(speech.label)
        .accessibilityValue(speech.value)
        .accessibilityHint(speech.hint ?? "")
        .accessibilityIdentifier("explore.seedCompass")
        .accessibilityShowsLargeContentViewer {
            Label(speech.value, systemImage: "location.north.line")
        }
    }

    private var isInRange: Bool {
        if case .inRange = state { return true }
        return false
    }

    private var inRangeSeedID: UUID? {
        if case .inRange(let seed) = state { return seed.id }
        return nil
    }

    @ViewBuilder private var needle: some View {
        switch state {
        case .pointing(let nearest):
            CompassNeedle(bearing: nearest.bearing.degrees, camera: camera, reduceMotion: reduceMotion)
                .transition(.opacity)
        case .noSeeds, .searching, .locationOff:
            // Rests north, dimmed: the tip only, no tail.
            CompassNeedleShape(part: .tip)
                .fill(.tertiary)
                .transition(.opacity)
        case .inRange:
            EmptyView()
        }
    }

    @ViewBuilder private var centre: some View {
        switch state {
        case .pointing(let nearest):
            Text(nearest.distanceText())
                .scaledFont(9, weight: .semibold, relativeTo: .caption2)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 34)
                // The control does not grow with Dynamic Type, like the other map buttons.
                .dynamicTypeSize(...DynamicTypeSize.large)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.3), value: nearest.distanceMeters)
        case .inRange:
            SeedGlyph()
                .fill(Meadow.onAccent)
                .frame(width: 7.245, height: 13.8)
                .transition(.scale(scale: 0.8).combined(with: .opacity))
        case .noSeeds:
            Circle().fill(.tertiary).frame(width: 4, height: 4)
        case .searching:
            SearchingDot(reduceMotion: reduceMotion)
        case .locationOff:
            Path { $0.move(to: CGPoint(x: 1, y: 1)); $0.addLine(to: CGPoint(x: 17, y: 17)) }
                .stroke(.secondary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 18, height: 18)
        }
    }
}

/// `noSeeds`' centre dot, breathing while the next answer is on its way.
/// Still under Reduce Motion.
private struct SearchingDot: View {
    var reduceMotion: Bool
    @State private var dim = false

    var body: some View {
        Circle().fill(.secondary).frame(width: 4, height: 4)
            .opacity(dim ? 0.35 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dim = true }
            }
            .accessibilityHidden(true)
    }
}

/// Pressed: scale 0.94 (board 03). The glass adds its own highlight.
private struct CompassPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(Meadow.Motion.press, value: configuration.isPressed)
    }
}

/// The needle alone reads the live heading, so a map rotation redraws only it.
private struct CompassNeedle: View {
    var bearing: Double
    var camera: MapLiveCamera
    var reduceMotion: Bool
    /// Unwrapped, so the spring always takes the short way round.
    @State private var angle: Double?

    var body: some View {
        let target = SeedCompass.needleAngle(bearing: bearing, heading: camera.heading)
        ZStack {
            ZStack {
                CompassNeedleShape(part: .tip).fill(Color.accentColor)
                CompassNeedleShape(part: .tail).fill(.secondary)
            }
            .rotationEffect(.degrees(angle ?? target))
            // Reduce Motion: each new angle is a new needle, cross-faded in.
            .id(reduceMotion ? target.rounded() : 0)
            .transition(.opacity)
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : nil, value: target)
        .onChange(of: target) { oldTarget, newTarget in
            guard !reduceMotion else { angle = nil; return }
            let next = SeedCompass.unwrapped(newTarget, from: angle ?? oldTarget)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { angle = next }
        }
        .accessibilityHidden(true)
    }
}

/// Board 03's needle on the 44 pt canvas: the tip's apex 3.5 pt from the top
/// with an 8 pt base at y 10.5; the tail's apex 3.5 pt from the bottom with
/// a 5 pt base, 5 pt tall.
struct CompassNeedleShape: Shape {
    enum Part { case tip, tail }
    var part: Part

    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 44
        var path = Path()
        switch part {
        case .tip:
            path.move(to: CGPoint(x: 22 * unit, y: 3.5 * unit))
            path.addLine(to: CGPoint(x: 26 * unit, y: 10.5 * unit))
            path.addLine(to: CGPoint(x: 18 * unit, y: 10.5 * unit))
        case .tail:
            path.move(to: CGPoint(x: 22 * unit, y: 40.5 * unit))
            path.addLine(to: CGPoint(x: 19.5 * unit, y: 35.5 * unit))
            path.addLine(to: CGPoint(x: 24.5 * unit, y: 35.5 * unit))
        }
        path.closeSubpath()
        return path
    }
}

/// Board 03's seed glyph, 7.245 × 13.8.
private struct SeedGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        SVGPath.path("M3.6225 0C8.4525 4.025 8.4525 11.5 3.6225 13.8C-1.2075 11.5 -1.2075 4.025 3.6225 0Z")
            .applying(CGAffineTransform(scaleX: rect.width / 7.245, y: rect.height / 13.8))
    }
}

#Preview {
    let camera = MapLiveCamera()
    HStack(spacing: 16) {
        SeedCompassButton(state: .pointing(NearestSeed(distanceMeters: 400, bearing: .northEast)), camera: camera) {}
        SeedCompassButton(state: .pointing(NearestSeed(distanceMeters: 12_000, bearing: .south)), camera: camera) {}
        SeedCompassButton(state: .noSeeds, camera: camera) {}
        SeedCompassButton(state: .searching, camera: camera) {}
        SeedCompassButton(state: .locationOff, camera: camera) {}
    }
    .padding()
}
