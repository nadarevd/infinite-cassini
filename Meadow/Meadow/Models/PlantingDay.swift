import Foundation

/// Everything one person planted on one day, as a single Feed item.
///
/// The Feed used to carry one "planted a seed" row per planting, so a busy
/// planter buried everything else. The server (052, `activity_feed_days`)
/// now folds a person's plantings into one item per local day of the reader,
/// and this is that item: how many, where, and the newest songs for the strip.
///
/// Only the Feed tab groups. Profiles, likes, search and notifications keep
/// one row per planting, because there the single seed is the point.
struct PlantingDay: Hashable, Sendable {
    /// The day in the reader's calendar, as the server named it ("2026-03-10").
    var day: String
    /// Every planting the item stands for, including ones the strip leaves out.
    var count: Int
    /// The newest plantings, newest first, that resolved to a seed the reader
    /// may see. Fewer than `seedIDs` when one has gone or is hidden.
    var seeds: [Seed]
    /// What the server listed, newest first (at most `stripLimit`).
    var seedIDs: [UUID]

    /// How many songs the server lists for the strip.
    static let stripLimit = 12

    /// Songs counted but not drawn: the "+N" at the end of the strip.
    var hiddenCount: Int { max(0, count - seeds.count) }

    /// "planted 23 songs today in the GTA". The name is drawn just above, so
    /// the sentence starts at the verb. The place is the room name the server
    /// already uses for the feed, never a coordinate.
    func summary(place: String?, now: Date = .now, calendar: Calendar = .current) -> String {
        var words = "planted \(count) \(count == 1 ? "song" : "songs") \(Self.when(day, now: now, calendar: calendar))"
        if let place, !place.isEmpty { words += " in \(place)" }
        return words
    }

    /// "today", "yesterday", or "on March 10" (with the year once it is not
    /// this year's).
    static func when(_ day: String, now: Date, calendar: Calendar) -> String {
        guard let date = date(of: day, calendar: calendar) else { return "recently" }
        if calendar.isDate(date, inSameDayAs: now) { return "today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "yesterday" }
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        var style = Date.FormatStyle(date: .omitted, time: .omitted, locale: calendar.locale ?? .current,
                                     calendar: calendar, timeZone: calendar.timeZone)
            .month(.wide).day()
        if !sameYear { style = style.year() }
        return "on \(date.formatted(style))"
    }

    /// Noon of that day in `calendar`, so a daylight-saving jump never moves
    /// it into the day before.
    static func date(of day: String, calendar: Calendar) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// The server's key for a date in `calendar`: "yyyy-MM-dd".
    static func key(for date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// What VoiceOver reads for the strip's song.
    static func spokenTitle(_ seed: Seed) -> String {
        seed.isTrackWithheld ? "A mystery seed" : "\(seed.track.title) by \(seed.track.artistName)"
    }
}

/// The same grouping the server does, for the demo world (`MockBackend`).
///
/// Takes a whole, newest-first stream and folds every person's plantings on
/// one day of `calendar` into one item, with the newest planting's id and
/// time. A day with a single planting stays an ordinary planted row. Every
/// other kind passes through. Paging happens after this, as on the server.
enum PlantingDayGrouping {
    static func group(_ stream: [Activity], calendar: Calendar) -> [Activity] {
        struct Key: Hashable { var actor: UUID; var day: String }
        var plantings: [Key: [Activity]] = [:]
        for item in stream {
            guard case .planted = item.payload else { continue }
            plantings[Key(actor: item.actor.id, day: PlantingDay.key(for: item.createdAt, calendar: calendar)), default: []]
                .append(item)
        }

        var emitted: Set<Key> = []
        var result: [Activity] = []
        for item in stream.sorted(by: { $0.createdAt > $1.createdAt }) {
            guard case .planted = item.payload else { result.append(item); continue }
            let key = Key(actor: item.actor.id, day: PlantingDay.key(for: item.createdAt, calendar: calendar))
            guard !emitted.contains(key), let members = plantings[key] else { continue }
            emitted.insert(key)
            let newest = members.sorted { $0.createdAt > $1.createdAt }
            guard newest.count > 1, let head = newest.first else { result.append(item); continue }
            let seeds = newest.prefix(PlantingDay.stripLimit).compactMap(\.seed)
            result.append(Activity(
                id: head.id, actor: head.actor, createdAt: head.createdAt,
                payload: .plantedDay(PlantingDay(day: key.day, count: newest.count,
                                                 seeds: seeds, seedIDs: seeds.map(\.id))),
                counts: .init(),
                placeName: mostPlanted(newest)))
        }
        return result
    }

    /// The place planted in most, ties going to the newest, as the server does.
    static func mostPlanted(_ newestFirst: [Activity]) -> String? {
        var tally: [String: Int] = [:]
        for name in newestFirst.compactMap(\.placeName) { tally[name, default: 0] += 1 }
        let best = tally.values.max()
        return newestFirst.compactMap(\.placeName).first { tally[$0] == best }
    }
}
