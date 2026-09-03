import SwiftUI
import Charts

/// Your listening-on-foot dashboard.
///
/// Built on the Apple design principles: one hero metric rather than a wall of
/// equal-weight tiles (hierarchy over minimalism), material weight that encodes
/// that hierarchy, size-specific tracking, and critically damped motion — no
/// overshoot, because nothing here follows a gesture that carried momentum.
struct StatsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedSeed: Seed?
    @State private var revealed = false
    @State private var scrubbedDate: Date?

    /// Critically damped: graceful, non-distracting, never bouncy.
    private var reveal: Animation? {
        reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 1.0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                let stats = model.statsSummary
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        sectionHeader("On foot")
                        DistanceSection()
                    }
                    headlinePair(stats)
                    discoveries(stats)

                    if !model.activity.isEmpty {
                        activitySection
                    }

                    if let top = stats.topSeed, top.pickUpCount > 0 {
                        topSeedSection(top)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .navigationTitle("Stats")
            .refreshable {
                await model.loadGarden()
                await model.loadActivity()
            }
            .task {
                await model.loadGarden()
                await model.loadActivity()
                withAnimation(reveal) { revealed = true }
            }
            .sheet(item: $selectedSeed) { seed in
                SeedDetailSheet(seed: seed)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: - Headline pair

    private func headlinePair(_ stats: AppModel.StatsSummary) -> some View {
        HStack(spacing: 12) {
            headlineTile("leaf.fill", revealed ? stats.planted : 0, "Planted")
            headlineTile("basket.fill", revealed ? stats.collected : 0, "Collected")
        }
    }

    private func headlineTile(_ symbol: String, _ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.subheadline)
                .foregroundStyle(Color.accentColor)
            Text("\(value)")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .tracking(-0.5)
                .contentTransition(.numericText(value: Double(value)))
                .monospacedDigit()
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Secondary stats

    /// Deliberately lighter than the tiles above: these are supporting numbers,
    /// so they read as a list, not as six competing headlines.
    private func discoveries(_ stats: AppModel.StatsSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Reach")

            VStack(spacing: 0) {
                statRow("arrow.down.heart.fill", "Pickups", stats.pickupsReceived,
                        caption: "on seeds you planted")
                divider
                statRow("heart.fill", "Likes", stats.likesReceived,
                        caption: "on seeds you planted")
                divider
                statRow("music.mic", "Artists", stats.uniqueArtists,
                        caption: "discovered by collecting")
                divider
                statRow("music.note.list", "Genres", stats.uniqueGenres,
                        caption: "discovered by collecting")
            }
            .background(Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.06))
            .frame(height: 1)
            .padding(.leading, 48)
    }

    private func statRow(_ symbol: String, _ label: String, _ value: Int, caption: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.subheadline.weight(.medium))
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Text("\(revealed ? value : 0)")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(value)))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Activity

    private var activitySection: some View {
        let totalPlanted = model.activity.reduce(0) { $0 + $1.planted }
        let totalCollected = model.activity.reduce(0) { $0 + $1.collected }
        let scrubbed = scrubbedDate.flatMap { date in
            model.activity.first { Calendar.current.isDate($0.date, inSameDayAs: date) }
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                sectionHeader("Last 7 days")
                Spacer()
                // The readout swaps to the scrubbed day, so the chart answers a
                // question instead of just decorating.
                Group {
                    if let scrubbed {
                        // Two Texts side by side rather than concatenated: `+`
                        // on Text is deprecated in iOS 26.
                        HStack(spacing: 5) {
                            Text(scrubbed.date.formatted(.dateTime.weekday(.abbreviated)))
                                .foregroundStyle(.secondary)
                            Text("\(scrubbed.planted) planted · \(scrubbed.collected) collected")
                        }
                    } else {
                        Text("\(totalPlanted) planted · \(totalCollected) collected")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .contentTransition(.opacity)
            }

            Chart(model.activity) { day in
                BarMark(
                    x: .value("Day", day.date, unit: .day),
                    y: .value("Planted", revealed ? day.planted : 0))
                .foregroundStyle(by: .value("Kind", "Planted"))
                .position(by: .value("Kind", "Planted"))
                .cornerRadius(4)

                BarMark(
                    x: .value("Day", day.date, unit: .day),
                    y: .value("Collected", revealed ? day.collected : 0))
                .foregroundStyle(by: .value("Kind", "Collected"))
                .position(by: .value("Kind", "Collected"))
                .cornerRadius(4)

                if let scrubbed, Calendar.current.isDate(scrubbed.date, inSameDayAs: day.date) {
                    RuleMark(x: .value("Day", day.date, unit: .day))
                        .foregroundStyle(Color.primary.opacity(0.15))
                        .zIndex(-1)
                }
            }
            .chartXSelection(value: $scrubbedDate)
            .chartForegroundStyleScale([
                "Planted": Color.accentColor,
                "Collected": Color.blue,
            ])
            .chartLegend(position: .top, alignment: .leading, spacing: 8)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                    AxisValueLabel()
                }
            }
            .frame(height: 180)
            .padding(16)
            .background(Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 1.0), value: revealed)
        }
    }

    // MARK: - Top seed

    private func topSeedSection(_ seed: Seed) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Most popular seed")

            Button {
                selectedSeed = seed
            } label: {
                SeedRowView(seed: seed)
                    .padding(14)
                    .background(Color(.secondarySystemBackground),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
    }
}
