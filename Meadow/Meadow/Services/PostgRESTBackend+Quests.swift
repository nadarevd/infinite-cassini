import Foundation

// Quests through 028's RPCs. In their own file because PostgRESTBackend.swift
// is already past the line limit.
extension PostgRESTBackend {
    /// PostgREST's answer for an RPC it has never heard of: 028 (or 034's
    /// `seed_areas`) not applied.
    static let missingFunctionCodes: Set<String> = ["PGRST202", "42883"]

    /// Runs a quest request, turning "no such function" into `unsupported`
    /// so the app can ship before the migration does.
    private func quests<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw MeadowBackendError.unsupported("Quests aren't on this server yet.")
        }
    }

    private struct QuestRow: Decodable {
        var id: String
        var cadence: QuestCadence
        var title: String
        var detail: String
        var symbol: String
        var target: Int
        var progress: Int
        var xp: Int
        var skinTier: SkinTier?
        var claimedAt: Date?

        var quest: Quest {
            Quest(id: id, cadence: cadence, title: title, detail: detail, symbolName: symbol,
                  target: target, progress: progress, xp: xp, skinTier: skinTier, claimedAt: claimedAt)
        }
    }

    private struct SkinRow: Decodable {
        var slot: String
        var tier: SkinTier
        var skinId: String?

        var reward: SkinReward { SkinReward(slot: slot, tier: tier, skinID: skinId) }
    }

    private struct ProgressRow: Decodable {
        struct Claim: Decodable {
            var id: String
            var title: String
            var symbol: String
            var xp: Int
            var claimedAt: Date
        }
        var xp: Int
        var showBadge: Bool
        var questsDone: Int
        var weekStreak: Int
        var skins: [SkinRow]
        var recentClaims: [Claim]

        var progress: QuestProgress {
            QuestProgress(xp: xp, showBadge: showBadge, questsDone: questsDone, weekStreak: weekStreak,
                          skins: skins.map(\.reward),
                          recentClaims: recentClaims.map {
                              CompletedQuest(questID: $0.id, title: $0.title, symbolName: $0.symbol,
                                             xp: $0.xp, claimedAt: $0.claimedAt)
                          })
        }
    }

    private struct ClaimRow: Decodable {
        var xpGained: Int
        var xp: Int
        var previousLevel: Int
        var level: Int
        var newSkins: [SkinRow]
    }

    private struct ClaimParams: Encodable {
        var questID: String
        enum CodingKeys: String, CodingKey { case questID = "quest_id" }
    }
    private struct SocialRow: Decodable {
        var id: String
        var title: String
        var detail: String
        var symbol: String
        var url: String
        var xp: Int
        var claimedAt: Date?

        /// Nil for a link the app would not open (`SocialQuest.isAllowed`).
        var quest: SocialQuest? {
            guard let link = URL(string: url), SocialQuest.isAllowed(link) else { return nil }
            return SocialQuest(id: id, title: title, detail: detail, symbolName: symbol, url: link, xp: xp,
                               claimedAt: claimedAt)
        }
    }

    private struct WalkParams: Encodable { var meters: Int }
    private struct VisibleParams: Encodable { var visible: Bool }

    /// The rows here are spelled in Swift; the server's snake case is
    /// converted on the way in. Dates as the main decoder reads them.
    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { container in
            let raw = try container.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: raw) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: raw) else {
                throw DecodingError.dataCorrupted(.init(codingPath: container.codingPath, debugDescription: raw))
            }
            return date
        }
        return decoder
    }()

    private func call(_ name: String, _ body: some Encodable = NoParams()) async throws -> Data {
        try await request("rpc/\(name)", method: "POST", body: try JSONEncoder().encode(body))
    }

    /// `quest_board()` and `my_progress()` as the app reads them.
    static func board(rows: Data, progress: Data, at now: Date = .now) throws -> QuestBoard {
        QuestBoard(quests: try decoder.decode([QuestRow].self, from: rows).map(\.quest),
                   progress: try decoder.decode(ProgressRow.self, from: progress).progress,
                   grantsRewards: true, syncedAt: now)
    }

    static func claim(_ data: Data) throws -> QuestClaim {
        let row = try decoder.decode(ClaimRow.self, from: data)
        return QuestClaim(xpGained: row.xpGained, xp: row.xp, previousLevel: row.previousLevel,
                          level: row.level, newSkins: row.newSkins.map(\.reward))
    }

    func questBoard() async throws -> QuestBoard {
        try await quests {
            async let rows = call("quest_board")
            async let progress = call("my_progress")
            return try await Self.board(rows: rows, progress: progress)
        }
    }

    static func socialQuests(_ data: Data) throws -> [SocialQuest] {
        try decoder.decode([SocialRow].self, from: data).compactMap(\.quest)
    }

    func socialQuests() async throws -> [SocialQuest] {
        try await quests { try Self.socialQuests(try await call("social_quests")) }
    }

    func openSocialQuest(_ id: String) async throws -> QuestClaim {
        try await quests { try Self.claim(try await call("open_social_quest", ClaimParams(questID: id))) }
    }

    func claimQuest(_ id: String) async throws -> QuestClaim {
        try await quests { try Self.claim(try await call("claim_quest", ClaimParams(questID: id))) }
    }

    func recordWalk(meters: Int) async throws {
        try await quests {
            _ = try await call("record_walk", WalkParams(meters: meters))
        }
    }

    func setQuestBadgeVisible(_ visible: Bool) async throws {
        try await quests {
            _ = try await call("set_quest_badge_visible", VisibleParams(visible: visible))
        }
    }
}
