import Foundation

extension AppModel {
    /// Equips a nameplate (nil for none) at once, then tells the server; a
    /// refusal puts the previous one back and says so.
    func equipNameplate(_ nameplateID: String?) async {
        guard me != nil else { return }
        let store = nameplates
        let failure = await NameplateEquip.run(
            to: nameplateID, from: me?.nameplateID,
            set: { [weak self] in self?.applyNameplate($0) },
            remote: { try await store.equip($0) })
        if let failure {
            toasts.error(NameplateEquip.message(for: store.definition(nameplateID)?.name, error: failure))
        }
    }
}

/// The optimistic equip, apart from AppModel so it can be tested.
enum NameplateEquip {
    /// Applies `new`, asks the server, and restores `previous` on failure.
    /// Returns the failure, nil when it went through.
    @MainActor
    static func run(to new: String?, from previous: String?,
                    set: (String?) -> Void,
                    remote: (String?) async throws -> Void) async -> Error? {
        guard new != previous else { return nil }
        set(new)
        do {
            try await remote(new)
            return nil
        } catch {
            set(previous)
            return error
        }
    }

    static func message(for name: String?, error: Error) -> String {
        let what = name.map { "Couldn't put on \($0)." } ?? "Couldn't take off your nameplate."
        return "\(what) \(error.localizedDescription)"
    }
}

/// Which quests grant a fantasy nameplate (docs/nameplates/CONTRACT.md,
/// lane S's 051). Sakura comes with level 10, on whichever claim crosses it.
enum NameplateRewards {
    /// Quest id to the nameplate its claim grants.
    static let byQuest: [String: String] = [
        "plant-25": "ember",
        "walk-50k": "starfield",
    ]
    /// Level to the nameplate reaching it grants.
    static let byLevel: [Int: String] = [10: "sakura"]

    static func nameplate(forQuest questID: String) -> String? { byQuest[questID] }

    /// Earned by `xp`'s level, for the demo world's ownership.
    static func earned(byLevel level: Int) -> [String] {
        byLevel.filter { level >= $0.key }.map(\.value)
    }

    /// The fantasy ids in `after` but not `before`, in catalog order: what
    /// a claim just granted, since claim_quest does not say.
    static func newlyEarned(before: Set<String>, after: Set<String>,
                            catalog: [NameplateDefinition]) -> [String] {
        catalog.filter { $0.group == .fantasy && after.contains($0.id) && !before.contains($0.id) }
            .sorted { $0.sort < $1.sort }
            .map(\.id)
    }
}

/// The picker's sections and tiles, apart from the view so it can be tested.
enum NameplatePickerLogic {
    enum TileState: Equatable { case equipped, owned, locked }

    struct Section: Identifiable, Equatable {
        var group: NameplateGroup
        var items: [NameplateDefinition]
        var id: NameplateGroup { group }
    }

    static let groupOrder: [NameplateGroup] = [.weather, .nature, .city, .fantasy]

    static func title(_ group: NameplateGroup) -> String {
        switch group {
        case .weather: "Weather"
        case .nature: "Nature"
        case .city: "Cities"
        case .fantasy: "Fantasy"
        }
    }

    static func sections(_ catalog: [NameplateDefinition]) -> [Section] {
        groupOrder.compactMap { group in
            let items = catalog.filter { $0.group == group }.sorted { $0.sort < $1.sort }
            return items.isEmpty ? nil : Section(group: group, items: items)
        }
    }

    /// Free ones are everybody's; earned ones only once granted.
    static func state(_ item: NameplateDefinition, owned: Set<String>, equipped: String?) -> TileState {
        if item.id == equipped { return .equipped }
        return item.availability == .free || owned.contains(item.id) ? .owned : .locked
    }

    static func canEquip(_ item: NameplateDefinition, owned: Set<String>) -> Bool {
        item.availability == .free || owned.contains(item.id)
    }

    /// "Free" (weather, nature, cities) and "To earn" (fantasy), each with its
    /// groups. Empty ones are left out.
    struct Gallery: Identifiable, Equatable {
        var title: String
        var sections: [Section]
        var id: String { title }
    }

    static func galleries(_ catalog: [NameplateDefinition]) -> [Gallery] {
        let all = sections(catalog)
        let free = all.filter { $0.group != .fantasy }
        let earn = all.filter { $0.group == .fantasy }
        return [Gallery(title: "Free", sections: free), Gallery(title: "To earn", sections: earn)]
            .filter { !$0.sections.isEmpty }
    }

    /// The line under the name in the picker's preview.
    static func status(_ item: NameplateDefinition?, owned: Set<String>) -> String {
        guard let item else { return "No nameplate" }
        if item.availability == .free { return "Free" }
        if owned.contains(item.id) { return "Earned" }
        return item.earnHint ?? "Earned through quests"
    }

    /// What the Use button does for the tile in focus.
    static func action(for item: NameplateDefinition?, focusedNone: Bool, owned: Set<String>,
                       equipped: String?) -> CosmeticAction {
        if focusedNone { return equipped == nil ? .wearing : .use }
        guard let item else { return .locked }
        if item.id == equipped { return .wearing }
        return canEquip(item, owned: owned) ? .use : .locked
    }
}
