import Foundation

// Nameplates through lane S's RPCs (docs/nameplates/CONTRACT.md). Their own
// file because PostgRESTBackend.swift is already past the line limit.
extension PostgRESTBackend {
    private static let nameplatesMissing = MeadowBackendError.unsupported("Nameplates aren't on this server yet.")

    /// `my_nameplates()`: free ones plus earned ones, as ids.
    func ownedNameplates() async throws -> Set<String> {
        do {
            let data = try await request("rpc/my_nameplates", method: "POST", body: Data("{}".utf8))
            return Set(try JSONDecoder().decode([String].self, from: data))
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw Self.nameplatesMissing
        }
    }

    /// `equip_nameplate(nameplate_id)`; nil takes it off. MWN01 when not owned.
    func equipNameplate(_ nameplateID: String?) async throws {
        do {
            _ = try await request("rpc/equip_nameplate", method: "POST",
                                  body: try JSONEncoder().encode(EquipNameplateBody(nameplateID: nameplateID)))
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw Self.nameplatesMissing
        }
    }
}

/// `{"nameplate_id": null}` rather than `{}`: none is a value, not a missing key.
struct EquipNameplateBody: Encodable {
    var nameplateID: String?
    private enum CodingKeys: String, CodingKey { case nameplateID = "nameplate_id" }
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(nameplateID, forKey: .nameplateID)
    }
}
