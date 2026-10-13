import CoreLocation

/// What the map does when fetching nearby seeds fails, and which answer wins
/// when fetches overlap.
///
/// The server refuses a position more than 500 m from the last one it
/// accepted at over 100 m/s (`meadow_check_position`, MW430). Coming back
/// from a simulated walk, or out of a tunnel, is exactly that jump. The map
/// used to keep the seeds of the far-away place and wait for the next fix to
/// try again, but a phone lying still sends none, so it stayed wrong until
/// the person walked 60 m. Now it drops what cannot be near you and retries
/// on a timer, which outlasts the speed check without needing a fix.
enum NearbyRefetch {
    /// Seconds before each retry. 1.5 km clears the speed check after 15 s,
    /// 6 km after 60 s; past the last one, the next fix tries again.
    static let retryDelays: [TimeInterval] = [15, 30, 60, 120]

    static func retryDelay(afterFailures failures: Int) -> TimeInterval? {
        guard failures >= 1, failures <= retryDelays.count else { return nil }
        return retryDelays[failures - 1]
    }

    /// The seeds still worth drawing after a failed fetch from `here`: only
    /// those within the discovery radius. The rest belong to wherever the
    /// last successful fetch happened.
    static func keptAfterFailure(_ seeds: [Seed], at here: CLLocationCoordinate2D) -> [Seed] {
        seeds.filter { $0.distance(from: here) <= GameRules.discoveryRadius }
    }

    /// Whether a fetch's answer may replace the map's seeds. Fetches started
    /// per fix overlap; one from the old spot answering last must not win.
    static func isCurrent(fetch: Int, latestStarted: Int) -> Bool {
        fetch == latestStarted
    }
}
