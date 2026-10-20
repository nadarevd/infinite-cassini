import Foundation
import Observation

enum NameplateGroup: String, CaseIterable, Codable, Hashable, Sendable {
    case weather, nature, city, fantasy
}

enum NameplateAvailability: String, Codable, Hashable, Sendable {
    case free, earned
}

/// One nameplate in the catalog (without its art: see `NameplateStore.scene`).
struct NameplateDefinition: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var name: String
    var group: NameplateGroup
    var availability: NameplateAvailability
    var earnHint: String?
    var sort: Int
}

/// The nameplate catalog and what this account owns.
///
/// Works before the first fetch and offline: it starts from the catalog and
/// scenes bundled with the app, then the last catalog cached on disk, then
/// the server's (`nameplate_catalog()`, `my_nameplates()`). A server scene is
/// drawn only when it decodes and its `art_version` is at least the bundled
/// one's; otherwise the bundled copy is.
@MainActor
@Observable
final class NameplateStore {
    /// Active nameplates, by sort.
    private(set) var catalog: [NameplateDefinition]
    /// Ids owned: every free one, plus earned ones from the server.
    private(set) var owned: Set<String>
    /// True once a server catalog has been read (fetched or cached).
    private(set) var isSynced = false

    @ObservationIgnored private weak var backend: MeadowBackend?
    @ObservationIgnored private let cacheURL: URL?
    /// Server scenes by id, with their art version.
    @ObservationIgnored private var art: [String: (version: Int, scene: NameplateScene)] = [:]
    @ObservationIgnored private var renderers: [String: (version: Int, renderer: NameplateRenderer)] = [:]
    @ObservationIgnored private let bundledVersions: [String: Int]

    /// The store the app made, for plates drawn outside its environment.
    static weak var current: NameplateStore?

    init(backend: MeadowBackend?, cacheURL: URL? = NameplateStore.defaultCacheURL) {
        self.backend = backend
        self.cacheURL = cacheURL
        let rows = Self.bundledRows()
        bundledVersions = Dictionary(rows.map { ($0.id, $0.artVersion) }, uniquingKeysWith: { a, _ in a })
        catalog = Self.bundled
        owned = Set(Self.bundled.filter { $0.availability == .free }.map(\.id))
        if let cached = Self.readCache(cacheURL) {
            apply(cached)
            isSynced = true
        }
        Self.current = self
    }

    // MARK: - Reading

    func definition(_ id: String?) -> NameplateDefinition? {
        guard let id else { return nil }
        return catalog.first { $0.id == id }
    }

    func isOwned(_ id: String) -> Bool { owned.contains(id) }

    /// The scene to draw: the server's when usable, else the bundled copy.
    func scene(for id: String) -> NameplateScene? {
        art[id]?.scene ?? NameplateLibrary.bundled.scene(for: id)
    }

    /// Compiled once per id and art version, shared by every plate on screen.
    func renderer(for id: String) -> NameplateRenderer? {
        guard let server = art[id] else { return NameplateLibrary.bundled.renderer(for: id) }
        if let cached = renderers[id], cached.version == server.version { return cached.renderer }
        let renderer = NameplateRenderer(scene: server.scene)
        renderers[id] = (server.version, renderer)
        return renderer
    }

    // MARK: - Syncing

    /// Fetches the catalog and what this account owns. A failure keeps what
    /// is already shown; a server without nameplates keeps the bundled ones.
    func load() async {
        guard let backend else { return }
        if let rows = try? await backend.nameplateCatalog(), !rows.isEmpty {
            apply(rows)
            isSynced = true
            Self.writeCache(rows, to: cacheURL)
        }
        if let ids = try? await backend.ownedNameplates() {
            owned = Set(catalog.filter { $0.availability == .free }.map(\.id)).union(ids)
        }
    }

    /// Server only: the caller updates the profile optimistically.
    func equip(_ nameplateID: String?) async throws {
        guard let backend else { return }
        try await backend.equipNameplate(nameplateID)
        if let nameplateID { owned.insert(nameplateID) }
    }

    private func apply(_ rows: [NameplateCatalogRow]) {
        catalog = rows.sorted { ($0.sort, $0.id) < ($1.sort, $1.id) }.map(\.definition)
        owned.formUnion(catalog.filter { $0.availability == .free }.map(\.id))
        art = [:]
        for row in rows {
            if let scene = row.art, row.artVersion >= (bundledVersions[row.id] ?? 0) {
                art[row.id] = (row.artVersion, scene)
            }
        }
    }

    // MARK: - Bundle and disk

    /// The catalog shipped with the app, in sort order.
    nonisolated static let bundled: [NameplateDefinition] = bundledRows().map(\.definition)

    nonisolated static let defaultCacheURL: URL? = FileManager.default
        .urls(for: .cachesDirectory, in: .userDomainMask).first?
        .appending(path: "nameplate-catalog-v\(NameplateScene.supportedVersion).json")

    /// `nameplate-catalog.json` from the bundle (rows without art).
    nonisolated static func bundledRows(bundle: Bundle = .main) -> [NameplateCatalogRow] {
        let bundles = [bundle, Bundle(for: NameplateRenderer.self)]
        for b in bundles {
            if let url = b.url(forResource: "nameplate-catalog", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let rows = try? JSONDecoder().decode([NameplateCatalogRow].self, from: data) {
                return rows.sorted { $0.sort < $1.sort }
            }
        }
        return []
    }

    nonisolated static func readCache(_ url: URL?) -> [NameplateCatalogRow]? {
        guard let url, let data = try? Data(contentsOf: url),
              let rows = try? JSONDecoder().decode([NameplateCatalogRow].self, from: data), !rows.isEmpty else { return nil }
        return rows
    }

    nonisolated static func writeCache(_ rows: [NameplateCatalogRow], to url: URL?) {
        guard let url, let data = try? JSONEncoder().encode(rows) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
