import SwiftUI

/// The map's live heading, written by the map on every frame of a rotation
/// and read only by the compass needle, so turning the map re-renders the
/// needle and nothing else.
@MainActor @Observable
final class MapLiveCamera {
    /// Degrees east of north the map's up points, on every camera frame
    /// that turns it by more than a hair, so the needle follows a rotation
    /// continuously instead of in steps.
    var heading: Double = 0
    /// When the camera last moved. Read by the rustle when a gust is due,
    /// never in a body, so it is not tracked.
    @ObservationIgnored var movedAt = Date.distantPast

    func cameraMoved(heading newHeading: Double) {
        movedAt = .now
        if abs(SeedCompass.unwrapped(newHeading, from: heading) - heading) > 0.25 { heading = newHeading }
    }

    func cameraSettled(heading newHeading: Double) {
        movedAt = .now
        if heading != newHeading { heading = newHeading }
    }

    var isSettled: Bool { Date.now.timeIntervalSince(movedAt) >= Rustle.settleTime }
}

/// Figma `Explore/Icon/Seed compass` (802:40831): a 44 pt glass circle, like
/// Locate, whose leaf needle turns about its centre toward the nearest seed.
/// How far is spoken (VoiceOver value, Large Content), not drawn: the needle
/// owns the circle so its direction reads at a glance.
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
        case .noSeeds, .locationOff:
            // Rests north, dimmed: nothing to point at.
            ExploreGlyph.seedCompass.sized(32)
                .opacity(0.35)
                .transition(.opacity)
        case .searching:
            SearchingNeedle(reduceMotion: reduceMotion)
                .transition(.opacity)
        case .inRange:
            EmptyView()
        }
    }

    @ViewBuilder private var centre: some View {
        switch state {
        case .inRange:
            SeedGlyph()
                .fill(Meadow.onAccent)
                .frame(width: 7.245, height: 13.8)
                .transition(.scale(scale: 0.8).combined(with: .opacity))
        case .locationOff:
            Path { $0.move(to: CGPoint(x: 1, y: 1)); $0.addLine(to: CGPoint(x: 17, y: 17)) }
                .stroke(Meadow.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 18, height: 18)
        case .pointing, .noSeeds, .searching:
            EmptyView()
        }
    }
}

/// `searching`: the resting needle breathing while the next answer is on its
/// way. Still under Reduce Motion.
private struct SearchingNeedle: View {
    var reduceMotion: Bool
    @State private var dim = false

    var body: some View {
        ExploreGlyph.seedCompass.sized(32)
            .opacity(dim ? 0.2 : 0.45)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dim = true }
            }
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
///
/// What drives it: the map camera's heading (`MapLiveCamera`), not the
/// device compass. The needle sits on the map, so it points the way the seed
/// lies *on the map*: `bearing - map heading`. The map does not follow the
/// device heading, so the phone's compass would point it wrong whenever the
/// two differ. The bearing changes as you walk (new location, new nearest).
///
/// How it moves: a display-linked timeline eases the drawn angle toward the
/// target every frame (`SeedCompass.approach`), the short way round, and
/// sleeps once it lands. Retargeting mid-turn bends the motion instead of
/// restarting a spring, so there are no jumps or stalls across 0/360.
private struct CompassNeedle: View {
    var bearing: Double
    var camera: MapLiveCamera
    var reduceMotion: Bool
    @State private var dial = NeedleDial()

    var body: some View {
        let target = SeedCompass.needleAngle(bearing: bearing, heading: camera.heading)
        Group {
            if reduceMotion {
                // Reduce Motion: no turning; each new direction cross-fades in.
                ExploreGlyph.seedCompass.sized(32)
                    .rotationEffect(.degrees(target))
                    .id(target.rounded())
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: target.rounded())
            } else {
                TimelineView(.animation(paused: SeedCompass.isSettled(dial.angle ?? target, at: target))) { context in
                    ExploreGlyph.seedCompass.sized(32)
                        .rotationEffect(.degrees(dial.angle ?? target))
                        .onChange(of: context.date) { _, now in dial.step(toward: target, at: now) }
                }
            }
        }
        .onChange(of: target) { dial.wake() }
        .accessibilityHidden(true)
    }
}

/// The needle's drawn angle, unwrapped, stepped once per display frame.
@MainActor @Observable
final class NeedleDial {
    var angle: Double?
    @ObservationIgnored private var lastStep: Date?

    func step(toward target: Double, at now: Date) {
        guard let current = angle else { angle = target; lastStep = now; return }
        let elapsed = lastStep.map { now.timeIntervalSince($0) } ?? 1.0 / 60
        lastStep = now
        let next = SeedCompass.approach(current, toward: target, elapsed: elapsed)
        if next != current { angle = next }
    }

    /// The timeline was asleep: the next frame's step starts from now, not
    /// from when it fell asleep.
    func wake() { lastStep = nil }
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
