import Foundation

/// The seeds this account has revealed on this device. The server (036's
/// `seed_reveals`) is the source of truth; this only keeps a server without
/// it from turning a seed you already saw back into a mystery.
struct RevealedSeeds {
    /// Enough for months of walking; the oldest go first.
    static let limit = 2_000

    private let defaults: UserDefaults
    private let key: String
    private(set) var ids: [UUID]

    init(user: UUID, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        key = "meadow.revealed.\(user.uuidString)"
        ids = (defaults.stringArray(forKey: key) ?? []).compactMap(UUID.init(uuidString:))
    }

    var set: Set<UUID> { Set(ids) }

    mutating func insert(_ new: some Sequence<UUID>) {
        var known = set
        let added = new.filter { known.insert($0).inserted }
        guard !added.isEmpty else { return }
        ids = Array((ids + added).suffix(Self.limit))
        defaults.set(ids.map(\.uuidString), forKey: key)
    }
}
