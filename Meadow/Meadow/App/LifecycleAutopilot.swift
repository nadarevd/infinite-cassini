#if DEBUG
import CoreLocation
import Foundation

/// The `lifecycle` scene: every marker beat on the demo map, in turn, through
/// the same data changes the app makes (board 12 storyboards).
@MainActor
enum LifecycleAutopilot {
    static func run(_ model: AppModel) async {
        for _ in 0..<40 where model.nearbySeeds.isEmpty {
            try? await Task.sleep(for: .milliseconds(250))
        }
        let all = model.nearbySeeds
        guard let first = all.first else { return }
        let viewer = model.backend.currentUserID

        step("leave")
        model.debugEditNearby { $0 = [] }
        await pause(1.2)
        step("enter")
        model.debugEditNearby { $0 = all }
        await pause(1.6)

        step("expire")
        let expiring = all.last { $0.planterID != viewer } ?? first
        model.debugEditNearby { seeds in
            if let index = seeds.firstIndex(where: { $0.id == expiring.id }) { seeds[index].expiresAt = .now }
        }
        model.debugEditNearby { $0.removeAll { $0.id == expiring.id } }
        await pause(1.4)

        // Clears the spot first, so the plant lands alone rather than in a cluster.
        if let here = model.location.currentCoordinate {
            model.debugEditNearby { $0.removeAll { $0.distance(from: here) < 80 } }
            await pause(0.8)
        }
        step("plant")
        _ = await model.plantSeed(track: first.track, message: nil)
        await pause(1.8)

        step("live")
        if let here = model.location.currentCoordinate {
            let live = Seed(id: UUID(), planterID: UUID(), planterMarkerSkin: .cherryBlossom, track: first.track,
                        latitude: here.latitude, longitude: here.longitude + 0.0012,
                        createdAt: .now, expiresAt: .now.addingTimeInterval(86_400))
            model.debugEditNearby { $0.append(live) }
        }
        await pause(1.6)

        if let target = loneSeed(in: model.nearbySeeds, viewer: viewer) {
            step("collect")
            model.debugEditNearby { seeds in
                if let index = seeds.firstIndex(where: { $0.id == target.id }) { seeds[index].isCollectedByMe = true }
            }
            await pause(1.6)
        }
        if let target = model.nearbySeeds.first(where: { !$0.isCollectedByMe && $0.planterID != viewer }) {
            step("collect-failed")
            model.markerBeats.collectFailed(target.id)
            await pause(1.2)
        }
        if let genre = model.nearbyGenres.first {
            step("filter")
            model.activeGenreFilter = genre
            await pause(1.4)
            model.activeGenreFilter = nil
            await pause(1.4)
        }
        step("end")
    }

    /// The open seed farthest from any other, so it draws as its own marker.
    private static func loneSeed(in seeds: [Seed], viewer: UUID?) -> Seed? {
        seeds.filter { !$0.isCollectedByMe && $0.planterID != viewer }.max { lhs, rhs in
            gap(lhs, seeds) < gap(rhs, seeds)
        }
    }

    private static func gap(_ seed: Seed, _ seeds: [Seed]) -> Double {
        seeds.filter { $0.id != seed.id }.map { $0.distance(from: seed.coordinate) }.min() ?? .infinity
    }

    private static func step(_ name: String) { Autopilot.mark("lifecycle-" + name) }

    private static func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
#endif
