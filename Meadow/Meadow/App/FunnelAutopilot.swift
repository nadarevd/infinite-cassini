#if DEBUG
import CoreLocation
import Foundation

/// The `funnel` scene: a walk from the rustle into the demo world, through
/// the same location fixes a real walk sends (`Meadow/Map Engagement` · 07).
@MainActor
enum FunnelAutopilot {
    /// Metres per step and seconds between steps: a brisk, filmable walk.
    static let step: CLLocationDistance = 12
    static let interval = 0.3

    static func run(_ model: AppModel) async {
        let anchor = model.location.currentCoordinate ?? MockFixtures.torontoAnchor
        // The demo world is planted around the first fix.
        model.location.debugPlace(at: anchor)
        for _ in 0..<60 where model.nearbySeeds.isEmpty {
            try? await Task.sleep(for: .milliseconds(250))
        }
        (model.backend as? MockBackend)?.debugForgetReveals()
        // West of everything: only the rustle says seeds are out there.
        let start = MockFixtures.offset(anchor, east: -650, north: 0)
        model.location.debugPlace(at: start)
        Autopilot.mark("funnel-rustle")
        try? await Task.sleep(for: .seconds(2.5))
        Autopilot.mark("funnel-walk")
        // East along the demo world's middle, past M83, Passionfruit,
        // Mr. Brightside and Super Shy, each within the ring of the path.
        var east = -650.0
        while east < 200, !Task.isCancelled {
            east += step
            model.location.debugPlace(at: MockFixtures.offset(anchor, east: east, north: 0))
            try? await Task.sleep(for: .seconds(interval))
        }
        Autopilot.mark("funnel-end")
    }
}
#endif
