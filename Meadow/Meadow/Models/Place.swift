import Foundation

/// A named area people share.
///
/// The unit the community feed is scoped to, in place of a radius. A circle
/// drawn around each person gives everyone a different feed and can never name
/// itself; a place is a room, and rooms are what people join and defend.
///
/// Boroughs differ in area by two orders of magnitude — Kensington–Chinatown is
/// about 1.5 km², Toronto is 630 — so no single radius can stand in for this.
struct Place: Identifiable, Codable, Hashable, Sendable {
    /// Stable and human-readable: `city:toronto`, `area:toronto/scarborough`.
    /// Server-assigned once boundary polygons exist; derived from the gazetteer
    /// name until then, which is why it has to be slugged rather than free text.
    let id: String
    var name: String
    var level: Level

    /// How wide an area is. Ordered, so "widen" is one step up.
    enum Level: Int, Codable, Comparable, CaseIterable, Sendable {
        /// Kensington–Chinatown, Birchcliffe–Cliffside. The default room.
        case neighbourhood = 0
        /// Scarborough, North York, Downtown. Where a quiet neighbourhood widens to.
        case district = 1
        /// Toronto, Markham, Mississauga. The floor — nobody gets an empty feed.
        case city = 2

        static func < (lhs: Level, rhs: Level) -> Bool { lhs.rawValue < rhs.rawValue }

        var noun: String {
            switch self {
            case .neighbourhood: return "neighbourhood"
            case .district:      return "area"
            case .city:          return "city"
            }
        }
    }

    /// Slugged so the same area always resolves to the same room, whatever
    /// casing or punctuation the gazetteer hands back this time.
    static func id(_ level: Level, _ name: String, within parent: String? = nil) -> String {
        let slug = name.lowercased()
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "–", with: "-")
            .unicodeScalars
            .map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" }
            .reduce(into: "") { result, character in
                if character == "-", result.last == "-" { return }
                result.append(character)
            }
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))

        let prefix: String
        switch level {
        case .neighbourhood: prefix = "nbhd"
        case .district:      prefix = "area"
        case .city:          prefix = "city"
        }
        // The parent contributes its slug, not its own prefixed id — otherwise
        // ids nest their prefixes: `nbhd:city:toronto/downtown-toronto`.
        let scope = parent.map { $0.split(separator: ":").last.map(String.init) ?? $0 }
        return scope.map { "\(prefix):\($0)/\(slug)" } ?? "\(prefix):\(slug)"
    }
}

/// Where a row was written: the point the map needs, and the chain of named
/// areas the feed needs.
///
/// Both are stamped at write time. Computing either at read time would put a
/// distance calculation or a point-in-polygon test in the feed's hot path,
/// which is the one place that has to stay a plain indexed lookup.
struct WriteLocation: Sendable {
    var latitude: Double
    var longitude: Double
    /// Finest first. Stored flat on the row rather than as a parent pointer, so
    /// a feed scoped to *any* level in the chain is one lookup, not a walk.
    var places: [Place]

    var placeIDs: [String] { places.map(\.id) }
    var placeName: String? { places.first?.name }
}
