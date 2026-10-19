import Foundation
import Observation

/// Walking distance over time.
///
/// The odometer was a single cumulative number, which can answer "how far in
/// total" and nothing else. Charts need history, so distance is bucketed by
/// hour — the finest grain any view needs (the Day chart), and a whole year of
/// it is only ~8,760 entries.
@MainActor
@Observable
final class DistanceLog {

    private(set) var metersByHour: [Date: Double] = [:]

    private let fileURL: URL
    private var pendingSave = false

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        fileURL = support.appendingPathComponent("meadow-distance.json")
        load()
    }

    // MARK: - Recording

    func record(_ meters: Double, at date: Date = .now) {
        guard meters > 0 else { return }
        let hour = Self.calendar.dateInterval(of: .hour, for: date)?.start ?? date
        metersByHour[hour, default: 0] += meters
        scheduleSave()
    }

    /// Total distance ever recorded — what the old odometer reported.
    var totalMeters: Double { metersByHour.values.reduce(0, +) }

    func total(in interval: DateInterval) -> Double {
        // Half-open [start, end): DateInterval.contains includes its end, which
        // would count an hour on a bucket boundary in both neighbours.
        metersByHour.reduce(0) { sum, entry in
            entry.key >= interval.start && entry.key < interval.end ? sum + entry.value : sum
        }
    }

    // MARK: - Bucketing

    /// One bar in a chart: the bucket's start, and the metres inside it.
    struct Bucket: Identifiable, Hashable {
        var start: Date
        var meters: Double
        var id: Date { start }

        var kilometres: Double { meters / 1000 }
    }

    /// Bars covering `interval`, one per `unit`, including empty ones so the
    /// axis stays evenly spaced.
    func buckets(in interval: DateInterval, unit: Calendar.Component) -> [Bucket] {
        var result: [Bucket] = []
        var cursor = interval.start

        while cursor < interval.end {
            guard let next = Self.calendar.date(byAdding: unit, value: 1, to: cursor) else { break }
            let slice = DateInterval(start: cursor, end: min(next, interval.end))
            result.append(Bucket(start: cursor, meters: total(in: slice)))
            cursor = next
        }
        return result
    }

    // MARK: - Demo history

    /// Backfills believable walking history so the Month/6M/Year charts have
    /// something to show. Mock mode only — never fabricate data for a real user.
    /// Marks the on-disk log as invented, so a later run on the real backend
    /// can tell fabricated walking from a real user's and throw it away.
    private static let demoFlagKey = "meadow.distance.isDemoSeeded"

    #if DEBUG
    func seedDemoHistoryIfEmpty() {
        guard metersByHour.isEmpty else { return }
        UserDefaults.standard.set(true, forKey: Self.demoFlagKey)

        var generator = SeededGenerator(seed: 20260903)
        let calendar = Self.calendar
        let today = calendar.startOfDay(for: .now)

        for dayOffset in 0..<400 {
            guard let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            // Some days you just don't go out — but never the two most recent,
            // or the default Week view opens looking broken.
            if dayOffset > 1, Double.random(in: 0...1, using: &generator) < 0.18 { continue }

            let weekday = calendar.component(.weekday, from: day)
            let weekendBoost = (weekday == 1 || weekday == 7) ? 1.6 : 1.0
            let dayTotal = Double.random(in: 900...6800, using: &generator) * weekendBoost

            // Spread it over plausible waking hours rather than one lump.
            let latestHour = dayOffset == 0 ? calendar.component(.hour, from: .now) : 21
            guard latestHour >= 7 else { continue }

            let walks = Int.random(in: 2...5, using: &generator)
            for _ in 0..<walks {
                let hour = Int.random(in: 7...latestHour, using: &generator)
                guard let slot = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) else { continue }
                metersByHour[slot, default: 0] += dayTotal / Double(walks)
            }
        }
        save()
    }
    #endif

    // MARK: - Persistence

    private struct Entry: Codable {
        var hour: Date
        var meters: Double
    }

    private static let calendar = Calendar.current

    /// Throws away demo history once the app is talking to a real server.
    ///
    /// The seeding is guarded on the mock backend, but the *file* it wrote is
    /// not — so switching to the server left four hundred days of invented
    /// walking sitting in the Stats charts, which is exactly the kind of thing
    /// that makes a product untrustworthy the first time someone notices.
    func discardDemoHistory() {
        guard UserDefaults.standard.bool(forKey: Self.demoFlagKey) else { return }
        metersByHour = [:]
        UserDefaults.standard.removeObject(forKey: Self.demoFlagKey)
        save()
    }

    /// Forgets all history, for a sign-out: walking belongs to the account.
    func clear() {
        metersByHour = [:]
        UserDefaults.standard.removeObject(forKey: Self.demoFlagKey)
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return }
        metersByHour = Dictionary(entries.map { ($0.hour, $0.meters) }, uniquingKeysWith: +)
    }

    /// Walking fires location updates constantly; coalesce writes to one a second.
    private func scheduleSave() {
        guard !pendingSave else { return }
        pendingSave = true
        Task {
            try? await Task.sleep(for: .seconds(1))
            pendingSave = false
            save()
        }
    }

    private func save() {
        let entries = metersByHour.map { Entry(hour: $0.key, meters: $0.value) }
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

/// Deterministic RNG so the demo history is identical on every launch.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
