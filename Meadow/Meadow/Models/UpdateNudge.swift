import Foundation
import StoreKit

/// "A newer Meadow is ready": when a tester's build is older than the one the
/// owner last put on TestFlight (`latest_app_version`, 041).
///
/// The audit of 2026-10-15 saw most testers on 0.1.0 and 0.2.0, which use
/// the old radii. TestFlight's own update notice is easy to miss; this is
/// one quiet toast, at most once a day.
enum UpdateNudge {
    static let interval: TimeInterval = 24 * 3600
    static let lastShownKey = "meadow.updateNudge.lastShown"
    /// Opens the TestFlight app, where the update button is.
    static let testFlightURL = URL(string: "itms-beta://")!

    /// Whether this install came from TestFlight. The nudge is about
    /// TestFlight builds and opens TestFlight, so an App Store install never
    /// shows it: the App Store updates its own apps, and a store build that
    /// sends people to TestFlight would point at a beta (Guideline 2.2).
    /// TestFlight installs are in StoreKit's sandbox environment; App Store
    /// installs are production and Xcode runs are `.xcode`.
    static func isTestFlightInstall() async -> Bool {
        guard let result = try? await AppTransaction.shared else { return false }
        switch result {
        case .verified(let transaction), .unverified(let transaction, _):
            return transaction.environment == .sandbox
        }
    }

    /// Never in a paid-launch build: App Review installs run in the sandbox
    /// too, so `isTestFlightInstall` alone cannot keep the toast from them.
    static func shouldShow(current: String, latest: String?, lastShown: Date?, now: Date = .now,
                           paidLaunch: Bool = BetaMode.paidLaunch) -> Bool {
        guard !paidLaunch else { return false }
        guard let latest, isOlder(current, than: latest) else { return false }
        guard let lastShown else { return true }
        return now.timeIntervalSince(lastShown) >= interval
    }

    /// Dotted numbers compared part by part, a missing part as 0 ("0.3" is
    /// "0.3.0"). Anything that is not a version is never older.
    static func isOlder(_ current: String, than latest: String) -> Bool {
        guard let mine = parts(current), let theirs = parts(latest) else { return false }
        for index in 0..<max(mine.count, theirs.count) {
            let a = index < mine.count ? mine[index] : 0
            let b = index < theirs.count ? theirs[index] : 0
            if a != b { return a < b }
        }
        return false
    }

    private static func parts(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".").map { Int($0) }
        guard !parts.isEmpty, !parts.contains(nil) else { return nil }
        return parts.compactMap { $0 }
    }
}
