import Foundation

/// The app's own share of `meadow_check_position` (014): every RPC that takes
/// a position (nearby, reveal, nearest, areas, collect) spends from one
/// per-account budget of 30 a minute and 600 an hour, and past it the server
/// says MW429 "Slow down a little".
///
/// The audit of 2026-10-15 counted 517 of those refusals in 72 hours, from
/// people simply walking: a fix every few metres asked for reveals, the
/// compass and the rustle areas on top of the map itself. So the app now
/// spends under the server's ceiling, keeping the lowest tiers for what
/// people asked for: a decoration stops asking long before the map does,
/// and the map long before a collect. After a refusal everything waits,
/// doubling the wait for each refusal in a row.
struct PositionBudget {
    enum Use: Int, Comparable {
        /// The compass hint and the rustle areas: decoration nobody asked for.
        case hint
        /// The seeds on the map and their reveals.
        case map
        /// A collect: something a person (or their auto-collect) did.
        case user

        static func < (lhs: Use, rhs: Use) -> Bool { lhs.rawValue < rhs.rawValue }

        /// Which RPCs spend the budget, by PostgREST path.
        init?(path: String) {
            switch path {
            case "rpc/nearest_seed", "rpc/seed_areas": self = .hint
            case "rpc/nearby_seeds_v3", "rpc/nearby_seeds", "rpc/reveal_seed": self = .map
            case "rpc/collect_seed": self = .user
            default: return nil
            }
        }

        /// Calls this use may have made in the last minute and hour. The
        /// server allows 30 and 600; `user` stops just short of both.
        var ceiling: (minute: Int, hour: Int) {
            switch self {
            case .hint: (12, 240)
            case .map: (22, 480)
            case .user: (27, 580)
            }
        }
    }

    /// Waits after a refusal in a row: the server's minute has to roll over.
    static let pauses: [TimeInterval] = [60, 120, 300]
    /// After a location jump (MW430) the server needs time, not fewer calls.
    static let jumpPause: TimeInterval = 15

    private(set) var spent: [Date] = []
    private(set) var pausedUntil: Date?
    private var refusalsInARow = 0

    /// Spends one call for `use`, or says no without spending.
    mutating func take(_ use: Use, now: Date = .now) -> Bool {
        if let pausedUntil, now < pausedUntil { return false }
        spent.removeAll { now.timeIntervalSince($0) >= 3600 }
        let lastMinute = spent.reversed().prefix { now.timeIntervalSince($0) < 60 }.count
        guard lastMinute < use.ceiling.minute, spent.count < use.ceiling.hour else { return false }
        spent.append(now)
        return true
    }

    /// The server refused anyway (another device on the account, or a clock
    /// that disagrees): stop asking for a while.
    mutating func refused(code: String, now: Date = .now) {
        switch code {
        case "MW429":
            pausedUntil = now.addingTimeInterval(Self.pauses[min(refusalsInARow, Self.pauses.count - 1)])
            refusalsInARow += 1
        case "MW430":
            pausedUntil = now.addingTimeInterval(Self.jumpPause)
        default:
            break
        }
    }

    /// A call went through, so the next refusal starts the pauses over.
    mutating func answered() { refusalsInARow = 0 }

    /// What a call the budget holds back throws: the server's own refusal, so
    /// every caller's MW429 handling applies unchanged.
    static let refusal = BackendError.constraint(code: "MW429",
                                                 message: "Slow down a little. Try again in a few minutes.")

    /// A refusal that is about pace, not about the person: never a toast for
    /// something the app asked by itself.
    static func isPaceRefusal(_ error: Error) -> Bool {
        if case BackendError.constraint(let code, _) = error { return code == "MW429" || code == "MW430" }
        return false
    }
}

/// Location fixes handled one at a time, with only the newest one waiting.
///
/// Each fix used to start its own pass (refetch, reveals, auto-collect) in a
/// separate task, so a phone walking at a fix every few metres had several
/// passes in flight at once, each asking the server about nearly the same
/// spot. Now a fix that arrives mid-pass replaces any other waiting fix, and
/// the pass after it starts from the newest position.
struct FixCoalescer<Fix> {
    private(set) var isBusy = false
    private(set) var waiting: Fix?

    /// True when the caller should handle `fix` now; otherwise it waits.
    mutating func arrive(_ fix: Fix) -> Bool {
        guard !isBusy else { waiting = fix; return false }
        isBusy = true
        return true
    }

    /// The fix to handle next, or nil when the pass is over.
    mutating func finished() -> Fix? {
        guard let next = waiting else { isBusy = false; return nil }
        waiting = nil
        return next
    }
}
