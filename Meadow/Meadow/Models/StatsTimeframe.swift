import Foundation

/// The Health-app timeframe strip: D / W / M / 6M / Y.
///
/// Deep history is the analysis Meadow+ sells, so the longer ranges carry a
/// `requiresPremium` flag. Moving that line later is a one-line change here.
enum StatsTimeframe: String, CaseIterable, Identifiable, Hashable {
    case day, week, month, sixMonths, year

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .day:       return "D"
        case .week:      return "W"
        case .month:     return "M"
        case .sixMonths: return "6M"
        case .year:      return "Y"
        }
    }

    /// The strip's ranges: all of them for a member, and for everybody once
    /// Meadow+ is sold (free then sees padlocks); free in the beta sees D/W.
    static func shown(isMember: Bool, sellsPlus: Bool) -> [StatsTimeframe] {
        allCases.filter { isMember || sellsPlus || !$0.requiresPremium }
    }

    var requiresPremium: Bool {
        switch self {
        case .day, .week:                 return false
        case .month, .sixMonths, .year:   return true
        }
    }

    /// Granularity of a single bar.
    var bucketUnit: Calendar.Component {
        switch self {
        case .day:       return .hour
        case .week:      return .day
        case .month:     return .day
        case .sixMonths: return .weekOfYear
        case .year:      return .month
        }
    }

    /// What one page of the chart covers, described for `Calendar`.
    private var pageSpan: (unit: Calendar.Component, count: Int) {
        switch self {
        case .day:       return (.day, 1)
        case .week:      return (.weekOfYear, 1)
        case .month:     return (.month, 1)
        case .sixMonths: return (.month, 6)
        case .year:      return (.month, 12)
        }
    }

    /// Noun used in the comparison line ("vs previous week").
    var previousLabel: String {
        switch self {
        case .day:       return "yesterday"
        case .week:      return "previous week"
        case .month:     return "previous month"
        case .sixMonths: return "previous 6 months"
        case .year:      return "previous year"
        }
    }

    var averageCaption: String {
        switch self {
        case .day:       return "Total"
        default:         return "Daily average"
        }
    }

    /// The window shown, `pagesBack` pages before the one containing `now`.
    func interval(pagesBack: Int, now: Date = .now, calendar: Calendar = .current) -> DateInterval {
        let span = pageSpan
        var calendar = calendar
        calendar.firstWeekday = 2 // Monday, matching the quest week.

        switch self {
        case .day:
            let start = calendar.date(byAdding: .day, value: -pagesBack, to: calendar.startOfDay(for: now)) ?? now
            return DateInterval(start: start, end: calendar.date(byAdding: .day, value: 1, to: start) ?? start)

        case .week:
            let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            let start = calendar.date(byAdding: .weekOfYear, value: -pagesBack, to: thisWeek) ?? thisWeek
            return DateInterval(start: start, end: calendar.date(byAdding: .weekOfYear, value: 1, to: start) ?? start)

        case .month:
            let thisMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            let start = calendar.date(byAdding: .month, value: -pagesBack, to: thisMonth) ?? thisMonth
            return DateInterval(start: start, end: calendar.date(byAdding: .month, value: 1, to: start) ?? start)

        case .sixMonths, .year:
            // Trailing windows: the current month is the last bar.
            let thisMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            let end = calendar.date(byAdding: .month, value: 1 - pagesBack * span.count, to: thisMonth) ?? thisMonth
            let start = calendar.date(byAdding: .month, value: -span.count, to: end) ?? end
            return DateInterval(start: start, end: end)
        }
    }

    /// How the range reads under the headline, e.g. "Nov 26 – Dec 2, 2026".
    func rangeLabel(for interval: DateInterval, calendar: Calendar = .current) -> String {
        let lastMoment = interval.end.addingTimeInterval(-1)
        switch self {
        case .day:
            return interval.start.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        case .week, .month:
            let start = interval.start.formatted(.dateTime.month(.abbreviated).day())
            let end = lastMoment.formatted(.dateTime.month(.abbreviated).day().year())
            return "\(start) – \(end)"
        case .sixMonths, .year:
            let start = interval.start.formatted(.dateTime.month(.abbreviated).year())
            let end = lastMoment.formatted(.dateTime.month(.abbreviated).year())
            return "\(start) – \(end)"
        }
    }

    /// Label for one selected bar while scrubbing.
    func bucketLabel(for date: Date) -> String {
        switch self {
        case .day:       return date.formatted(.dateTime.hour())
        case .week:      return date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        case .month:     return date.formatted(.dateTime.month(.abbreviated).day())
        case .sixMonths: return "Week of \(date.formatted(.dateTime.month(.abbreviated).day()))"
        case .year:      return date.formatted(.dateTime.month(.wide).year())
        }
    }
}
