import Foundation

/// This week's planting: how many used, and this account's limit.
///
/// The limit comes from the server (`planting_allowance`, 021) because it is
/// per account: 10 for everybody, more for a curator. The app used to assume
/// `GameRules.freeWeeklyDropLimit` for everyone, which would have told the
/// official account it was out of seeds at ten.
struct PlantingAllowance: Equatable, Decodable {
    var used: Int
    var weeklyLimit: Int

    enum CodingKeys: String, CodingKey {
        case used
        case weeklyLimit = "weekly_limit"
    }

    static let standard = PlantingAllowance(used: 0, weeklyLimit: GameRules.freeWeeklyDropLimit)

    var remaining: Int { max(0, weeklyLimit - used) }
}
