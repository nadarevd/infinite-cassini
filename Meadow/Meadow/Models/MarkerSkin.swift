import Foundation

/// A marker skin, by its stable ID. What a profile equips, what a seed
/// carries, and what the server's `marker_skin_catalog` (029) and quests grant.
///
/// The IDs are a published contract: quests grant skins by these strings, and
/// the server stores them. A rename needs a server migration (031) and an
/// entry in `legacy`, so older servers and saved data still decode.
///
/// Retired IDs (`classic`, `gold`, `neon` before 0.3.0; `collab-playful`,
/// `premium-minimal`, `vinyl-edition` in 0.3.0) still arrive from older
/// servers and saved data. They are mapped here, once, so nothing past
/// decoding ever sees them.
struct MarkerSkin: RawRepresentable, Codable, Hashable, Identifiable, Sendable {
    let rawValue: String

    init(rawValue: String) {
        self.rawValue = Self.legacy[rawValue] ?? rawValue
    }

    var id: String { rawValue }

    static let matte = MarkerSkin(rawValue: "matte")
    static let glossy = MarkerSkin(rawValue: "glossy")
    static let metallicGold = MarkerSkin(rawValue: "metallic-gold")
    static let brushedSilver = MarkerSkin(rawValue: "brushed-silver")
    static let polishedChrome = MarkerSkin(rawValue: "polished-chrome")
    static let liquidGlass = MarkerSkin(rawValue: "liquid-glass")
    static let frostedGlass = MarkerSkin(rawValue: "frosted-glass")
    static let iridescent = MarkerSkin(rawValue: "iridescent")
    static let eldertree = MarkerSkin(rawValue: "eldertree")
    static let sparkle = MarkerSkin(rawValue: "sparkle")
    static let cherryBlossom = MarkerSkin(rawValue: "cherry-blossom")
    static let vinyl = MarkerSkin(rawValue: "vinyl")

    /// What every retired ID became. Mirrors `current_marker_skin_id` (029,
    /// 031) so the app and the server agree on what somebody already had.
    static let legacy: [String: String] = [
        "classic": "matte",
        "gold": "metallic-gold",
        "neon": "liquid-glass",
        "collab-playful": "sparkle",
        "premium-minimal": "eldertree",
        "vinyl-edition": "vinyl"
    ]

    /// The 0.3.0 retired ID a server without 031 still stores for `skin`.
    static func retiredID(for skin: MarkerSkin) -> String? {
        ["collab-playful", "premium-minimal", "vinyl-edition"].first { legacy[$0] == skin.rawValue }
    }

    /// How this skin draws. An ID this build does not know (a newer server
    /// catalogue) draws as Matte rather than failing.
    var definition: MarkerSkinDefinition { MarkerSkinCatalog.bundled.definition(for: self) }
}

extension MarkerSkinDefinition {
    func chassis(for shape: MarkerShape) -> Chassis {
        shape == .square ? squareChassis ?? chassis : chassis
    }

    func artworkRect(_ shape: MarkerShape) -> CGRect {
        guard shape == .circle, let inset = artworkInset else { return MarkerGeometry.artworkRect(shape) }
        return MarkerGeometry.bodyRect.insetBy(dx: inset, dy: inset)
    }
}

/// The two silhouette families. Every skin draws in both; which one a person
/// uses is their choice, stored next to the skin (`profiles.marker_shape`).
enum MarkerShape: String, Codable, CaseIterable, Hashable, Sendable {
    case circle, square

    var displayName: String {
        switch self {
        case .circle: "Circle"
        case .square: "Rounded square"
        }
    }
}

/// One skin, as data. Adding a skin is a new entry in `MarkerSkins.json`
/// (plus decoration assets if it has any); nothing in the renderer changes.
/// The same shape can come from a server catalogue later.
struct MarkerSkinDefinition: Codable, Hashable, Identifiable, Sendable {
    var id: MarkerSkin
    var name: String
    var rarity: Rarity
    var availability: Availability
    /// One line in the picker on how a locked skin is had.
    var howToGet: String
    var chassis: Chassis
    /// The rounded square's chassis when it differs (Vinyl: a sleeve, not a disc).
    var squareChassis: Chassis?
    var edge: Edge
    /// Inset of the circle's artwork from the body edge; 4 pt unless set
    /// (Vinyl: 10, a 28 pt label). The square always shows the 36 pt artwork.
    var artworkInset: Double?
    /// Asset base name; the renderer appends `Circle` or `Square`.
    var decoration: String?
    var animation: MarkerAnimation?
    /// How its markers enter, leave, plant and collect; the board's sprout
    /// unless a skin declares its own (none does yet).
    var lifecycle: MarkerLifecycleStyle?

    /// Rarest last: the picker orders locked skins by this.
    enum Rarity: String, Codable, CaseIterable, Sendable { case common, rare, epic, legendary, edition }
    enum Availability: String, Codable, Sendable { case free, earned, purchasable, edition }

    /// Fills, bottom first, in marker points (the 48 × 66 box).
    struct Chassis: Codable, Hashable, Sendable {
        var fills: [MarkerPaint]
        var innerShadows: [MarkerShadow] = []
        var dropShadows: [MarkerShadow]
        var backdrop: Backdrop?
        /// Opacity of a fine monotone grain (Brushed Silver).
        var grain: Double?
    }

    enum Backdrop: String, Codable, Sendable { case liquidGlass, frosted }

    struct Edge: Codable, Hashable, Sendable {
        /// Inside stroke on the silhouette, with its own vertical gradient.
        var specular: MarkerPaint?
        var specularWidth: Double = 0
        /// Opacity of the 0.5 pt black hairline on the outline.
        var hairline: Double?
    }
}

enum MarkerPaintKind: String, Codable, Sendable { case solid, linear, radial, angular }

/// A paint: gradient kind, stops, and geometry in marker points.
struct MarkerPaint: Codable, Hashable, Sendable {
    var kind: MarkerPaintKind
    var stops: [MarkerGradientStop]
    /// Linear: start. Radial and angular: centre.
    var from: MarkerPoint?
    /// Linear: end.
    var end: MarkerPoint?
    /// Radial: horizontal and vertical radius.
    var radius: MarkerPoint?

    enum CodingKeys: String, CodingKey { case kind, stops, from, end = "to", radius }
}

struct MarkerGradientStop: Codable, Hashable, Sendable {
    /// `#RRGGBB` or `#RRGGBBAA`.
    var color: String
    var location: Double

    enum CodingKeys: String, CodingKey { case color, location = "at" }
}

struct MarkerPoint: Codable, Hashable, Sendable {
    var horizontal: Double
    var vertical: Double

    enum CodingKeys: String, CodingKey { case horizontal = "x", vertical = "y" }
}

struct MarkerShadow: Codable, Hashable, Sendable {
    var color: String
    var offsetX: Double
    var offsetY: Double
    /// Figma's blur radius.
    var blur: Double

    enum CodingKeys: String, CodingKey { case color, offsetX = "x", offsetY = "y", blur }
}

/// Motion a skin plays on select, by name (05 · Motion spec).
enum MarkerAnimation: String, Codable, Sendable {
    /// Four petals fall from the left blossoms.
    case petals
    /// Five sparkles bloom around the ring.
    case sparkle
    /// Circle: the label turns once. Square: the disc slides out of the sleeve and back.
    case record
    /// The canopy sways about the body centre.
    case rustle
}

/// A skin's lifecycle beats, by name (`Meadow/Markers` · 12). A skin with its
/// own enter or collect adds a case here and says so in `MarkerSkins.json`.
enum MarkerLifecycleStyle: String, Codable, Sendable {
    /// Grow from the terminal, sink into it (board 13).
    case sprout
}

/// Every skin this build can draw, from the bundled `MarkerSkins.json`.
struct MarkerSkinCatalog: Codable, Sendable {
    var skins: [MarkerSkinDefinition]

    static let bundled: MarkerSkinCatalog = {
        guard let url = Bundle.main.url(forResource: "MarkerSkins", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(MarkerSkinCatalog.self, from: data),
              !catalog.skins.isEmpty
        else {
            // A missing or broken catalogue is a build error, not a runtime
            // state: the tests decode the file. This keeps markers drawing.
            assertionFailure("MarkerSkins.json is missing or invalid")
            return MarkerSkinCatalog(skins: [.fallback])
        }
        return catalog
    }()

    func definition(for skin: MarkerSkin) -> MarkerSkinDefinition {
        skins.first { $0.id == skin } ?? skins.first { $0.id == .matte } ?? .fallback
    }
}

extension MarkerSkinDefinition {
    /// Matte, for the impossible case of no catalogue at all.
    static let fallback = MarkerSkinDefinition(
        id: .matte, name: "Matte", rarity: .common, availability: .free, howToGet: "Free",
        chassis: Chassis(fills: [MarkerPaint(kind: .solid, stops: [MarkerGradientStop(color: "#4FCC84", location: 0)])],
                         dropShadows: []),
        edge: Edge(hairline: 0.14))
}

extension MarkerSkinCatalog {
    /// The Meadow+ skins ("Part of Meadow+"), had by membership alone.
    static var plusSkins: Set<MarkerSkin> {
        Set(bundled.skins.filter { $0.availability == .purchasable }.map(\.id))
    }

    /// What you own: the server's list, with the Meadow+ skins added for a
    /// member and taken away from everybody else.
    static func owned(_ server: Set<MarkerSkin>, isMember: Bool) -> Set<MarkerSkin> {
        isMember ? server.union(plusSkins) : server.subtracting(plusSkins)
    }
}
