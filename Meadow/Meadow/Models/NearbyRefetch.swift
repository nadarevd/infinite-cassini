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

    // MARK: - Freshness

    /// How old the map's seeds may get while Explore is on screen. Before
    /// 1.2.4 they were fetched only at launch and after walking 150 m, so a
    /// seed someone else planted nearby never showed until a relaunch.
    /// Three calls a minute, well inside the map's 22 (`PositionBudget`).
    static let refreshInterval: TimeInterval = 20
    /// How often the map checks whether its seeds are due.
    static let checkInterval: TimeInterval = 5
    /// Back on Explore, or back from the background: seeds older than this
    /// are fetched at once.
    static let returnAge: TimeInterval = 5

    /// Whether seeds fetched at `fetchedAt` are due again at `now`. Never
    /// fetched counts as due.
    static func isStale(fetchedAt: Date?, now: Date, maxAge: TimeInterval) -> Bool {
        guard let fetchedAt else { return true }
        return now.timeIntervalSince(fetchedAt) >= maxAge
    }

    /// Whether the map may refresh now: not under a finger, and not while
    /// the person flings the map about (a follow glide is fine; it never
    /// settles while walking).
    static func mayRefresh(touching: Bool, cameraSettled: Bool, following: Bool) -> Bool {
        !touching && (cameraSettled || following)
    }
}
