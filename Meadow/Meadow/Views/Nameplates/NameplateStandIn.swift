import SwiftUI

// =============================================================================
// STAND-IN. DELETE THIS FILE WHEN LANE R MERGES.
//
// A minimal NameplateView + NameplateStore with the API in
// docs/nameplates/CONTRACT.md, so lane U's screens build before lane R's
// renderer lands: a static gradient per group, no scenes, no animation.
// Everything lane U wrote talks only to the names below; lane R's file must
// provide the same ones:
//   NameplateView(nameplateID:name:subtitle:avatar:size:), NameplateSize .full/.compact
//   NameplateStore(backend:), .catalog, .owned, .load(), .definition(_:), .isOwned(_:), .equip(_:)
//   NameplateDefinition (id, name, group, availability, earnHint, sort), NameplateGroup, NameplateAvailability
// =============================================================================

enum NameplateGroup: String, CaseIterable, Codable, Hashable, Sendable {
    case weather, nature, city, fantasy
}

enum NameplateAvailability: String, Codable, Hashable, Sendable {
    case free, earned
}

struct NameplateDefinition: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var name: String
    var group: NameplateGroup
    var availability: NameplateAvailability
    var earnHint: String?
    var sort: Int
}

enum NameplateSize: Hashable, Sendable {
    case full, compact
}

/// The catalog and what you own. Stand-in: the bundled list only, owned =
/// free + `my_nameplates()`.
@MainActor
@Observable
final class NameplateStore {
    @ObservationIgnored private weak var backend: MeadowBackend?
    private(set) var catalog: [NameplateDefinition] = NameplateStore.bundled
    private(set) var owned: Set<String> = Set(NameplateStore.bundled.filter { $0.availability == .free }.map(\.id))

    init(backend: MeadowBackend?) {
        self.backend = backend
    }

    func load() async {
        guard let backend, let fetched = try? await backend.ownedNameplates() else { return }
        owned = Set(catalog.filter { $0.availability == .free }.map(\.id)).union(fetched)
    }

    func definition(_ id: String?) -> NameplateDefinition? {
        guard let id else { return nil }
        return catalog.first { $0.id == id }
    }

    func isOwned(_ id: String) -> Bool { owned.contains(id) }

    /// Server only: the caller updates the profile optimistically.
    func equip(_ nameplateID: String?) async throws {
        guard let backend else { return }
        try await backend.equipNameplate(nameplateID)
        if let nameplateID { owned.insert(nameplateID) }
    }

    nonisolated static let bundled: [NameplateDefinition] = {
        let weather = ["sunset": "Sunset", "snowfall": "Snowfall", "thunderstorm": "Thunderstorm", "aurora": "Aurora",
                       "nightstars": "Night Stars", "golden": "Golden Hour", "fog": "Fog"]
        let order: [(String, NameplateGroup)] = [
            ("sunset", .weather), ("snowfall", .weather), ("thunderstorm", .weather), ("aurora", .weather),
            ("nightstars", .weather), ("golden", .weather), ("fog", .weather),
            ("clouds", .nature), ("rain", .nature), ("meadow", .nature),
            ("toronto", .city), ("chicago", .city), ("newyork", .city), ("baltimore", .city),
            ("montreal", .city), ("vancouver", .city), ("seattle", .city), ("sanfrancisco", .city),
            ("boston", .city), ("losangeles", .city), ("miami", .city), ("washingtondc", .city),
            ("sakura", .fantasy), ("ember", .fantasy), ("starfield", .fantasy),
        ]
        let names = weather.merging([
            "clouds": "Clouds", "rain": "Rain", "meadow": "Meadow",
            "toronto": "Toronto", "chicago": "Chicago", "newyork": "New York", "baltimore": "Baltimore",
            "montreal": "Montreal", "vancouver": "Vancouver", "seattle": "Seattle",
            "sanfrancisco": "San Francisco", "boston": "Boston", "losangeles": "Los Angeles", "miami": "Miami",
            "washingtondc": "Washington DC", "sakura": "Sakura Branch", "ember": "Ember", "starfield": "Starfield",
        ]) { first, _ in first }
        let hints = ["sakura": "Reach level 10 in Quests.",
                     "ember": "Claim the Plant 25 seeds milestone in Quests.",
                     "starfield": "Claim the Walk 50 km milestone in Quests."]
        return order.enumerated().map { index, entry in
            NameplateDefinition(id: entry.0, name: names[entry.0] ?? entry.0, group: entry.1,
                                availability: entry.1 == .fantasy ? .earned : .free,
                                earnHint: hints[entry.0], sort: index)
        }
    }()
}

/// The row: avatar, name and subtitle over the plate. Stand-in: a static
/// gradient by group; nil draws the plain row.
struct NameplateView<Avatar: View>: View {
    var nameplateID: String?
    var name: String
    var subtitle: String?
    var avatar: Avatar
    var size: NameplateSize = .full

    init(nameplateID: String?, name: String, subtitle: String?, avatar: Avatar, size: NameplateSize = .full) {
        self.nameplateID = nameplateID
        self.name = name
        self.subtitle = subtitle
        self.avatar = avatar
        self.size = size
    }

    @ScaledMetric(relativeTo: .subheadline) private var avatarSize: CGFloat = 31

    var body: some View {
        HStack(spacing: 8) {
            avatar
                .frame(width: avatarSize, height: avatarSize)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: name).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                if let subtitle {
                    Text(verbatim: subtitle).font(.caption).foregroundStyle(.white.opacity(0.75))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, size == .full ? 7 : 4)
        .frame(maxWidth: size == .full ? .infinity : nil)
        .background { plate }
        .clipShape(.rect(cornerRadius: 12))
    }

    @ViewBuilder private var plate: some View {
        if let nameplateID {
            LinearGradient(colors: [Color.black.opacity(0.45), Self.tint(nameplateID)],
                           startPoint: .leading, endPoint: .trailing)
        } else {
            Color.white.opacity(0.08)
        }
    }

    private static func tint(_ id: String) -> Color {
        switch NameplateStore.bundled.first(where: { $0.id == id })?.group {
        case .weather: Color(red: 0.95, green: 0.55, blue: 0.35)
        case .nature: Color(red: 0.35, green: 0.70, blue: 0.45)
        case .city: Color(red: 0.40, green: 0.45, blue: 0.85)
        case .fantasy: Color(red: 0.80, green: 0.45, blue: 0.80)
        case nil: Color.gray
        }
    }
}
