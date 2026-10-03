import SwiftUI
import Charts

/// Distance over time, in the shape the Health app uses: a timeframe strip, an
/// average headline, a paged date range, and a scrubbable bar chart.
struct DistanceSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var timeframe: StatsTimeframe = .week
    @State private var pagesBack = 0
    @State private var scrubbed: Date?
    @State private var showPaywall = false
    @Namespace private var segment

    private var interval: DateInterval { timeframe.interval(pagesBack: pagesBack) }
    private var previous: DateInterval { timeframe.interval(pagesBack: pagesBack + 1) }
    private var buckets: [DistanceLog.Bucket] {
        model.distance.buckets(in: interval, unit: timeframe.bucketUnit)
    }

    /// Critically damped — nothing here follows a gesture that carried momentum.
    private var motion: Animation? {
        reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 1.0)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            timeframeStrip
            headline
            chart
        }
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onChange(of: timeframe) { _, _ in
            pagesBack = 0
            scrubbed = nil
        }
    }

    // MARK: - Timeframe strip

    private var timeframeStrip: some View {
        HStack(spacing: 4) {
            // Paid ranges are dropped from the strip rather than shown with a
            // padlock: there is no way to unlock them in this build, and a
            // control that can only ever refuse is worse than no control.
            ForEach(StatsTimeframe.allCases.filter { BetaMode.showsPaidFeatures || !$0.requiresPremium }) { option in
                let locked = option.requiresPremium && !model.isPremium

                Button {
                    if locked {
                        model.presentPaywall(.statsHistory(option.shortLabel))
                    } else {
                        withAnimation(motion) { timeframe = option }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(option.shortLabel)
                            .font(.subheadline.weight(.semibold))
                        if locked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 9, weight: .bold))
                        }
                    }
                    .foregroundStyle(timeframe == option ? Color.primary
                                     : locked ? Color.secondary.opacity(0.55) : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background {
                        if timeframe == option {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(.tertiarySystemBackground))
                                .matchedGeometryEffect(id: "selection", in: segment)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color(.tertiarySystemFill),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    // MARK: - Headline

    private var headline: some View {
        let selected = scrubbed.flatMap { date in
            buckets.first { isInside(date, $0) }
        }
        let total = buckets.reduce(0) { $0 + $1.meters }
        // Days with no walking still count against the average — otherwise a
        // single active day would read as a great week.
        let headlineMeters = selected?.meters ?? (timeframe == .day ? total : total / Double(max(1, buckets.count)))

        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(selected == nil ? timeframe.averageCaption.uppercased() : "SELECTED")
                    .font(.caption.weight(.semibold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)

                Spacer()
                pager
            }

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(headlineMeters / 1000, format: .number.precision(.fractionLength(2)))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .tracking(-1)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: headlineMeters))
                Text("km")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Text(selected.map { timeframe.bucketLabel(for: $0.start) }
                 ?? timeframe.rangeLabel(for: interval))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if selected == nil { comparison(total: total) }
        }
        .animation(motion, value: scrubbed)
    }

    private var pager: some View {
        HStack(spacing: 14) {
            Button {
                withAnimation(motion) { pagesBack += 1; scrubbed = nil }
            } label: {
                Image(systemName: "chevron.left")
            }
            .accessibilityLabel("Previous \(timeframe.shortLabel)")

            Button {
                withAnimation(motion) { pagesBack -= 1; scrubbed = nil }
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(pagesBack == 0)
            .opacity(pagesBack == 0 ? 0.3 : 1)
            .accessibilityLabel("Next \(timeframe.shortLabel)")
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
    }

    @ViewBuilder
    private func comparison(total: Double) -> some View {
        let priorTotal = model.distance.total(in: previous)

        if priorTotal > 0, total > 0 {
            let delta = (total - priorTotal) / priorTotal
            let up = delta >= 0

            Label {
                Text("\(abs(delta).formatted(.percent.precision(.fractionLength(0)))) vs \(timeframe.previousLabel)")
            } icon: {
                Image(systemName: up ? "arrow.up.right" : "arrow.down.right")
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(up ? Color.accentColor : .secondary)
            .padding(.top, 2)
        } else {
            // Keeps the headline block from resizing as you page around.
            Text(" ")
                .font(.caption)
                .padding(.top, 2)
        }
    }

    // MARK: - Chart

    private var chart: some View {
        Chart(buckets) { bucket in
            BarMark(
                x: .value("When", bucket.start, unit: timeframe.bucketUnit),
                y: .value("Distance", bucket.kilometres))
            .foregroundStyle(Color.accentColor)
            .cornerRadius(3)
            .opacity(scrubbed == nil || isScrubbed(bucket) ? 1 : 0.35)
        }
        .chartXSelection(value: $scrubbed)
        .chartYAxis {
            AxisMarks(position: .trailing) { _ in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.08))
                AxisValueLabel()
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: xStride, count: xStrideCount)) { _ in
                AxisGridLine().foregroundStyle(Color.primary.opacity(0.05))
                AxisValueLabel(format: xLabelFormat)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(height: 190)
        .animation(motion, value: timeframe)
        .animation(motion, value: pagesBack)
    }

    private func isInside(_ date: Date, _ bucket: DistanceLog.Bucket) -> Bool {
        guard let next = Calendar.current.date(byAdding: timeframe.bucketUnit, value: 1, to: bucket.start) else { return false }
        return date >= bucket.start && date < next
    }

    private func isScrubbed(_ bucket: DistanceLog.Bucket) -> Bool {
        guard let scrubbed else { return false }
        return isInside(scrubbed, bucket)
    }

    private var xStride: Calendar.Component {
        switch timeframe {
        case .day:       return .hour
        case .week:      return .day
        case .month:     return .weekOfYear
        case .sixMonths: return .month
        case .year:      return .month
        }
    }

    /// A label every six hours for a day. One per hour put twenty-four
    /// "12 AM"-wide labels on a 402pt phone and they ran into each other
    /// until nothing could be read; four marks (12a, 6a, 12p, 6p) are what
    /// Health and Screen Time show for the same span. The other ranges top
    /// out at twelve one-letter months, which already fit.
    private var xStrideCount: Int {
        timeframe == .day ? 6 : 1
    }

    private var xLabelFormat: Date.FormatStyle {
        switch timeframe {
        case .day:       return .dateTime.hour(.defaultDigits(amPM: .narrow))
        case .week:      return .dateTime.weekday(.narrow)
        case .month:     return .dateTime.day()
        case .sixMonths: return .dateTime.month(.narrow)
        case .year:      return .dateTime.month(.narrow)
        }
    }
}
