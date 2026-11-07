import Foundation

/// One line of the inbox, which may stand for several rows.
///
/// `MeadowNotification` already folds many people acting on one subject into
/// one row. This folds the other way: one person doing the same thing to many
/// subjects in a burst ("Alex picked up 12 of your seeds"), and milestones
/// that land together ("3 of your seeds grew into a Bloom"). The push sender
/// groups the same way (server 053), so the lock screen and the inbox agree.
///
/// Pure, so the rule is tested rather than rediscovered by scrolling.
struct NotificationGroup: Identifiable, Hashable, Sendable {

    /// Newest first. Never empty.
    let members: [MeadowNotification]

    var lead: MeadowNotification { members[0] }
    var isGrouped: Bool { members.count > 1 }
    var count: Int { members.count }
    var isRead: Bool { members.allSatisfy(\.isRead) }

    /// A single row keeps its own id, so a row that stops being grouped does
    /// not jump in the list. A group takes its newest member's.
    var id: String { isGrouped ? "group/\(lead.id)" : lead.id }

    /// How far apart two rows can be and still be one burst. Measured from
    /// the group's newest row, so a slow trickle across a day stays separate.
    static let window: TimeInterval = 60 * 60

    /// Groups rows in the order the inbox shows them (newest first). A group
    /// takes the place of its newest member.
    static func group(_ items: [MeadowNotification], window: TimeInterval = window) -> [NotificationGroup] {
        var groups: [[MeadowNotification]] = []
        var open: [String: Int] = [:]
        for item in items {
            if let key = key(for: item), let index = open[key],
               groups[index][0].lastEventAt.timeIntervalSince(item.lastEventAt) <= window {
                groups[index].append(item)
                continue
            }
            groups.append([item])
            if let key = key(for: item) { open[key] = groups.count - 1 }
        }
        return groups.map(NotificationGroup.init(members:))
    }

    /// What folds together, or nil for a row that never groups: one by many
    /// people already reads as a count of people, and a follow is about you.
    static func key(for item: MeadowNotification) -> String? {
        let wire = item.subject.wireKind
        guard wire != "you" else { return nil }
        if item.kind.hasActors {
            guard item.actorCount == 1, let actor = item.actors.first else { return nil }
            return "\(item.kind.key)/\(wire)/\(actor.id.uuidString)"
        }
        return "\(item.kind.key)/\(wire)"
    }

    // MARK: - Copy

    /// The sentence without the person, so a row can set their name in bold.
    /// The push says the same (auth/src/push.js, summarySentence).
    var action: String {
        guard isGrouped else { return lead.action() }
        let nouns = lead.subject.wireKind == "post" ? "posts" : "seeds"
        let counted = "\(count) of your \(nouns)"
        switch lead.kind {
        case .liked:     return "liked \(counted)"
        case .commented: return "commented on \(counted)"
        // Counts replies, not posts, as the push does.
        case .replied:   return "replied to you \(count) times"
        case .reposted:  return "reposted \(counted)"
        case .followed:  return "followed you"
        case .pickedUp:  return "picked up \(counted)"
        case .trending:  return "\(counted.capitalizedFirst) are gaining traction"
        case .grew(let stage): return "\(counted.capitalizedFirst) grew into a \(stage.label)"
        }
    }

    var message: String {
        guard isGrouped else { return lead.message }
        return lead.kind.hasActors ? "\(lead.actorPhrase) \(action)" : action
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
