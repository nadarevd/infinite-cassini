import Foundation

/// One `nameplate_catalog()` row. `art` is the scene when the server has one
/// this build can draw; an empty `{}`, a newer format or anything malformed
/// decodes as nil, and the bundled copy is drawn instead.
struct NameplateCatalogRow: Codable, Equatable, Sendable, Identifiable {
    typealias Group = NameplateGroup
    typealias Availability = NameplateAvailability

    var id: String
    var name: String
    var group: Group
    var availability: Availability
    var earnHint: String?
    var sort: Int
    var artVersion: Int
    var art: NameplateScene?

    enum CodingKeys: String, CodingKey {
        case id, name, availability, sort, art
        case group = "grp"
        case earnHint = "earn_hint"
        case artVersion = "art_version"
    }

    init(id: String, name: String, group: Group, availability: Availability, earnHint: String? = nil,
         sort: Int, artVersion: Int, art: NameplateScene? = nil) {
        self.id = id; self.name = name; self.group = group; self.availability = availability
        self.earnHint = earnHint; self.sort = sort; self.artVersion = artVersion; self.art = art
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        group = try c.decode(Group.self, forKey: .group)
        availability = try c.decode(Availability.self, forKey: .availability)
        earnHint = try c.decodeIfPresent(String.self, forKey: .earnHint)
        sort = try c.decodeIfPresent(Int.self, forKey: .sort) ?? 0
        artVersion = try c.decodeIfPresent(Int.self, forKey: .artVersion) ?? 0
        art = try? c.decodeIfPresent(NameplateScene.self, forKey: .art)
    }

    var definition: NameplateDefinition {
        NameplateDefinition(id: id, name: name, group: group, availability: availability,
                            earnHint: earnHint, sort: sort)
    }
}

// The catalog through 051's `nameplate_catalog()`. Ownership and equip are in
// PostgRESTBackend+Nameplates.swift.
extension PostgRESTBackend {
    func nameplateCatalog() async throws -> [NameplateCatalogRow] {
        do {
            let data = try await request("rpc/nameplate_catalog", method: "POST", body: Data("{}".utf8))
            return try JSONDecoder().decode([NameplateCatalogRow].self, from: data)
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw MeadowBackendError.unsupported("Nameplates aren't on this server yet.")
        }
    }
}
