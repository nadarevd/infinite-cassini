import SwiftUI

/// The rustle over the nearest seed's area: a few tufts scattered inside it,
/// one gusting every 6–10 s in turn. One map annotation; between gusts
/// nothing redraws (each tuft's timeline is paused while it is still).
///
/// It does not take `MarkerMotionStage`: the stage stops whatever played
/// before, and an ambient gust must never cut short a marker's select motion.
struct RustleAreaView: View {
    var zoom: Rustle.Zoom
    /// The area's radius on screen, in points.
    var radiusPoints: CGFloat
    /// A sheet, the open player or another tab is over the map.
    var isCovered: Bool
    var camera: MapLiveCamera
    /// Bumped by the compass tap: every tuft gusts once, centre first.
    var burst: Int
    /// Off for patches past `RustlePatches.maxAnimating`: drawn, never gusting.
    var animates = true
    /// The nearest area keeps the single patch's first gust; the others start
    /// at random so their cadences do not line up.
    var isNearest = true

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var points: [CGPoint] = []
    /// The gust each tuft is playing and when it started; absent while still.
    @State private var playing: [Int: (start: Date, gust: Rustle.Gust)] = [:]
    @State private var turn = 0

    private struct Conditions: Equatable {
        var covered: Bool
        var phase: ScenePhase
        var count: Int
        var animates: Bool
    }

    var body: some View {
        let reach = radiusPoints * Rustle.placementFraction
        let side = 2 * (reach + zoom.tuftWidth * 1.6)
        ZStack {
            ForEach(points.indices, id: \.self) { index in
                tuft(index)
                    .position(x: side / 2 + points[index].x * reach + rootOffset.width,
                              y: side / 2 + points[index].y * reach + rootOffset.height)
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // Re-rolled each time the area comes on screen: the tufts never sit
        // still long enough to be averaged into the seed's spot.
        .onAppear(perform: scatter)
        .onChange(of: zoom.tuftCount) { scatter() }
        .task(id: Conditions(covered: isCovered, phase: scenePhase, count: zoom.tuftCount,
                                    animates: animates)) { await runCadence() }
        .onChange(of: burst) { playCycle() }
    }

    /// From a tuft's root to the centre of its canvas, for `.position`.
    private var rootOffset: CGSize {
        if zoom == .far {
            let scale = zoom.tuftWidth / 20
            return CGSize(width: (RustleTuftArt.farCanvas.width / 2 - RustleTuftArt.farRoot.x) * scale,
                          height: (RustleTuftArt.farCanvas.height / 2 - RustleTuftArt.farRoot.y) * scale)
        }
        let scale = zoom.tuftWidth / RustleTuftArt.tuft.width
        return CGSize(width: (RustleTuftArt.canvas.width / 2 - RustleTuftArt.root.x) * scale,
                      height: (RustleTuftArt.canvas.height / 2 - RustleTuftArt.root.y) * scale)
    }

    private func tuft(_ index: Int) -> some View {
        let play = playing[index]
        // Paused, so a still tuft costs nothing per frame.
        return TimelineView(.animation(paused: play == nil)) { context in
            RustleTuftView(zoom: zoom,
                           time: play.map { context.date.timeIntervalSince($0.start) },
                           amplitude: play?.gust.amplitude ?? 1,
                           leaves: play?.gust.leaves ?? zoom.leafCount,
                           reduceMotion: reduceMotion)
        }
    }

    private var duration: Double {
        if reduceMotion { return Rustle.reducedDuration }
        return zoom == .far ? Rustle.farDuration : Rustle.cycleDuration
    }

    private func scatter() {
        var generator = SystemRandomNumberGenerator()
        points = (0..<zoom.tuftCount).map { _ in Rustle.randomPoint(using: &generator) }
        playing = [:]
        turn = Int.random(in: 0..<max(points.count, 1))
    }

    private func runCadence() async {
        guard animates else { return }
        var generator = SystemRandomNumberGenerator()
        var delay = Rustle.firstDelay(isNearest: isNearest, using: &generator)
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(delay))
            delay = Rustle.nextDelay(using: &generator)
            guard !Task.isCancelled else { return }
            guard Rustle.mayStart(cameraSettled: camera.isSettled, covered: isCovered,
                                  lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                  scenePhase: scenePhase) else { continue }
            playCycle()
        }
    }

    /// One cycle: this turn's tuft leads, the others may follow.
    private func playCycle() {
        guard !points.isEmpty else { return }
        var generator = SystemRandomNumberGenerator()
        // Reduce Motion: only the leader cross-fades (board 06).
        let plan = reduceMotion
            ? [turn: Rustle.Gust(delay: 0, amplitude: 1, leaves: zoom.leafCount)]
            : Rustle.cycle(leader: turn, tuftCount: points.count, zoom: zoom, using: &generator)
        turn = Rustle.nextTurn(after: turn, tuftCount: points.count)
        for (index, gust) in plan where playing[index] == nil {
            let start = Date.now.addingTimeInterval(gust.delay)
            playing[index] = (start, gust)
            Task {
                try? await Task.sleep(for: .seconds(gust.delay + duration))
                if playing[index]?.start == start { playing[index] = nil }
            }
        }
    }
}
