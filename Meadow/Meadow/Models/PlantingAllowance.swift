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

    enum CodingKeys: String, CodingKey {
        case used
        case weeklyLimit = "weekly_limit"
    }

    static let standard = PlantingAllowance(used: 0, weeklyLimit: GameRules.freeWeeklyDropLimit)

    /// Seeds left this week, or `nil` when there is no limit.
    var remaining: Int? { remaining(enforcing: GameRules.weeklyPlantingLimitEnabled) }

    var isUnlimited: Bool { remaining == nil }

    /// Seeds left with the client switch set either way, so the limited
    /// behaviour stays tested while the switch is off.
    func remaining(enforcing: Bool) -> Int? {
        guard enforcing, let weeklyLimit else { return nil }
        return max(0, weeklyLimit - used)
    }
}
