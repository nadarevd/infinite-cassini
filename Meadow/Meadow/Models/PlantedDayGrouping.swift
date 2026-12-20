import Foundation

/// A day's plantings by one person, shown as one row on their profile.
///
/// A walk with auto-plant on can leave a dozen "planted a seed" rows in an
/// afternoon, and they buried the person's real posts. Three or more on the
/// same day (the viewer's calendar) become one row with a carousel; one or
/// two stay as they were, since two rows are not yet a wall.
struct PlantedDay: Identifiable, Hashable {
    /// The day, as the viewer's calendar starts it.
    let day: Date
    let ownerID: UUID
    /// Newest first, as the list shows them.
    let plantings: [Activity]

    /// Stable across pages and refreshes: the same day is the same row, so a
    /// later page that adds seeds to it grows the row instead of moving it.
    var id: String { "planted-day-\(ownerID.uuidString)-\(Int(day.timeIntervalSince1970))" }

    var newest: Activity { plantings[0] }
    var seeds: [Seed] { plantings.compactMap(\.seed) }

    /// "planted 7 seeds in King-Spadina" when every planting names the same
    /// room, else "planted 7 seeds". The room is the only place a planting
    /// carries (`Activity.placeName`, never the point), so there is no wider
    /// area to fall back on without a lookup.
    var summary: String {
        let places = Set(plantings.map(\.placeName))
        if places.count == 1, let place = places.first ?? nil, !place.isEmpty {
            return "planted \(plantings.count) seeds in \(place)"
        }
        return "planted \(plantings.count) seeds"
    }

    /// "12 collects · 4 likes" from what the rows already carry, or nil when
    /// there is nothing to count. Never fetched for this.
    var totals: String? {
        let collects = seeds.reduce(0) { $0 + $1.pickUpCount }
        let likes = plantings.reduce(0) { $0 + $1.counts.likes }
        let parts = [collects > 0 ? (collects == 1 ? "1 collect" : "\(collects) collects") : nil,
                     likes > 0 ? (likes == 1 ? "1 like" : "\(likes) likes") : nil].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// One entry in a profile lane: a row as before, or a day of plantings.
enum ProfileLaneEntry: Identifiable, Hashable {
    case activity(Activity)
    case plantedDay(PlantedDay)

    var id: String {
        switch self {
        case .activity(let activity): activity.timelineID
        case .plantedDay(let day): day.id
        }
    }
}

/// Folds a lane's loaded rows into entries. Pure, over whatever pages are
/// loaded, so a later page simply re-runs it: a day that reaches three seeds
/// becomes a group, a group gains the new seeds, and nothing is listed twice.
/// `PlantedDayGroupingTests` pins the rules.
enum PlantedDayGrouping {
    static let threshold = 3

    /// Only the owner's own plantings group. Posts, replies, reposts (a
    /// repost is somebody choosing to put one back on their wall), the
    /// pinned post and a planting still being sent stay rows of their own.
    static func isGroupable(_ activity: Activity, ownerID: UUID) -> Bool {
        guard case .planted = activity.payload else { return false }
        return activity.actor.id == ownerID && activity.repostedBy == nil
            && !activity.isPinned && !activity.isPending
    }

    static func entries(_ items: [Activity], ownerID: UUID,
                        calendar: Calendar = .current) -> [ProfileLaneEntry] {
        var byDay: [Date: [Activity]] = [:]
        for item in items where isGroupable(item, ownerID: ownerID) {
            byDay[calendar.startOfDay(for: item.createdAt), default: []].append(item)
        }
        let groups: [Date: PlantedDay] = byDay.reduce(into: [:]) { result, pair in
            // One copy of each planting, newest first.
            var seen = Set<UUID>()
            let unique = pair.value.filter { seen.insert($0.id).inserted }
                .sorted { $0.createdAt > $1.createdAt }
            guard unique.count >= threshold else { return }
            result[pair.key] = PlantedDay(day: pair.key, ownerID: ownerID, plantings: unique)
        }

        var entries: [ProfileLaneEntry] = []
        var placed = Set<Date>()
        for item in items {
            guard isGroupable(item, ownerID: ownerID),
                  let group = groups[calendar.startOfDay(for: item.createdAt)] else {
                entries.append(.activity(item))
                continue
            }
            // The group sits where its newest planting would have.
            guard item.id == group.newest.id, placed.insert(group.day).inserted else { continue }
            entries.append(.plantedDay(group))
        }
        return entries
    }
}
