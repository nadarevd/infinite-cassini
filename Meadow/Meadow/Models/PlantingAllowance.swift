import Foundation

/// This week's planting: how many used, and this account's limit.
///
/// The limit comes from the server (`planting_allowance`, 021) because it is
/// per account: 10 for everybody, more for a curator. The app used to assume
/// `GameRules.freeWeeklyDropLimit` for everyone, which would have told the
/// official account it was out of seeds at ten.
///
/// A `nil` limit means planting is unlimited. The server answers
/// `weekly_limit: null` once 026 turns the limit off, and the app treats every
/// limit as unlimited while `GameRules.weeklyPlantingLimitEnabled` is false,
/// so planting is unlimited whether or not that migration has run.
struct PlantingAllowance: Equatable, Decodable {
    var used: Int
    var weeklyLimit: Int?
    /// Meadow+ launch (free: 3 a day inside the 10 a week). Absent on a server
    /// without the daily allowance, which then limits by the week only.
    var usedToday: Int?
    var dailyLimit: Int?
    /// When the next free seed grows back (MW005's `next_free_at`).
    var nextFreeAt: Date?

    enum CodingKeys: String, CodingKey {
        case used
        case weeklyLimit = "weekly_limit"
        case usedToday = "used_today"
        case dailyLimit = "daily_limit"
        case nextFreeAt = "next_free_at"
    }

    static let standard = PlantingAllowance(used: 0, weeklyLimit: GameRules.freeWeeklyDropLimit)

    /// Said wherever planting is refused for the allowance. No day and no
    /// number: the free limits are planned as 3 a day and 10 a week, so
    /// "They come back Monday" would be wrong for the daily one.
    static let outOfSeedsMessage = "You've planted all your seeds for now. More grow back soon."

    /// Whether the client enforces the allowance: the `GameRules` switch or
    /// paid launch, the same rule as the plant-limit card.
    static var isEnforced: Bool { GameRules.weeklyPlantingLimitEnabled || BetaMode.paidLaunch }

    /// When the server starts the free limits (`meadow_paid_launch_date()`,
    /// sheepjet 050). The server does not publish the date to the app, so it
    /// is named here; whether the limits are on yet comes from the server.
    static let freeLimitsStart = "4 November"

    /// Whether the free limits shown on the paywall and in Settings are not
    /// on yet, so the app must say when they start (2.3.1). True only when
    /// the server answered for a free account with no weekly limit, which it
    /// does until paid launch (042 `planting_allowance`). Unknown is false.
    static func freeLimitsPending(server: PlantingAllowance?, isMember: Bool) -> Bool {
        guard !isMember, let server else { return false }
        return server.weeklyLimit == nil
    }

    /// The paywall's note beside each benefit: "Free: 3 a day", or before
    /// the limits start, "Free from 4 November: 3 a day".
    static func freeNote(_ limit: String, pending: Bool) -> String {
        pending ? "Free from \(freeLimitsStart): \(limit)" : "Free: \(limit)"
    }

    /// Settings' footer under the free plan while the limits are not on yet.
    static let pendingFooter = "These limits start on \(freeLimitsStart). Until then, planting has no limit."

    /// Seeds left now, or `nil` when there is no limit.
    var remaining: Int? { remaining(enforcing: Self.isEnforced) }

    var isUnlimited: Bool { remaining == nil }

    /// Seeds left with the client switch set either way, so the limited
    /// behaviour stays tested while the switch is off. The lesser of what is
    /// left this week and what is left today.
    func remaining(enforcing: Bool) -> Int? {
        guard enforcing, let weeklyLimit else { return nil }
        let week = max(0, weeklyLimit - used)
        guard let dailyLimit else { return week }
        return min(week, max(0, dailyLimit - (usedToday ?? 0)))
    }
}

/// The plant-limit card (Figma 553:1646), asked before song picking so
/// nobody chooses a song only to be refused at the last step. Pure: the
/// allowance in, the card (or nothing) out.
struct PlantLimit: Equatable, Identifiable {
    var usedToday: Int
    var dailyLimit: Int?
    var usedThisWeek: Int
    var weeklyLimit: Int
    var nextFreeAt: Date?

    var id: String { "\(usedToday)/\(usedThisWeek)" }
    var isDaily: Bool { dailyLimit.map { usedToday >= $0 } ?? false }

    /// `enforcing` is the client's switch (`GameRules`) or paid launch; the
    /// server refuses anyway, this only saves the wasted song pick.
    static func check(_ allowance: PlantingAllowance, isMember: Bool, enforcing: Bool) -> PlantLimit? {
        guard enforcing, !isMember, let weekly = allowance.weeklyLimit else { return nil }
        let today = allowance.usedToday ?? 0
        let dailyFull = allowance.dailyLimit.map { today >= $0 } ?? false
        guard dailyFull || allowance.used >= weekly else { return nil }
        return PlantLimit(usedToday: today, dailyLimit: allowance.dailyLimit,
                          usedThisWeek: allowance.used, weeklyLimit: weekly,
                          nextFreeAt: allowance.nextFreeAt)
    }

    /// "6 h 12 min", the wait until `nextFreeAt`.
    static func countdown(to date: Date, from now: Date = .now) -> String {
        let minutes = max(1, Int(date.timeIntervalSince(now) / 60))
        let hours = minutes / 60
        if hours >= 24 { return "\(hours / 24) d \(hours % 24) h" }
        return hours > 0 ? "\(hours) h \(minutes % 60) min" : "\(minutes) min"
    }

    /// "6h 12m", inside the plant-limit sheet's dashed next-seed slot.
    static func shortCountdown(to date: Date, from now: Date = .now) -> String {
        let minutes = max(1, Int(date.timeIntervalSince(now) / 60))
        let hours = minutes / 60
        if hours >= 24 { return "\(hours / 24)d \(hours % 24)h" }
        return hours > 0 ? "\(hours)h \(minutes % 60)m" : "\(minutes)m"
    }

    /// "6 hours 12 minutes", what VoiceOver reads for that slot.
    static func spokenCountdown(to date: Date, from now: Date = .now) -> String {
        let minutes = max(1, Int(date.timeIntervalSince(now) / 60))
        var parts = DateComponents()
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.allowedUnits = minutes >= 60 ? [.hour, .minute] : [.minute]
        return formatter.string(from: parts)?.replacingOccurrences(of: ",", with: "") ?? countdown(to: date, from: now)
    }
}
