import SwiftUI
import Charts

/// Your listening-on-foot dashboard.
struct StatsView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedSeed: Seed?

    var body: some View {
        NavigationStack {
            ScrollView {
                let stats = model.statsSummary
                VStack(spacing: 16) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        StatChip(symbol: "leaf.fill", value: "\(stats.planted)", label: "seeds planted")
                        StatChip(symbol: "basket.fill", value: "\(stats.collected)", label: "seeds collected")
                        StatChip(symbol: "arrow.down.heart.fill", value: "\(stats.pickupsReceived)", label: "pickups on your seeds")
                        StatChip(symbol: "heart.fill", value: "\(stats.likesReceived)", label: "likes on your seeds")
                        StatChip(symbol: "music.mic", value: "\(stats.uniqueArtists)", label: "artists discovered")
                        StatChip(symbol: "music.note.list", value: "\(stats.uniqueGenres)", label: "genres discovered")
                    }
                    .padding(.horizontal, 16)

                    distanceCard(stats)

                    if !model.activity.isEmpty {
                        activityChart
                    }

                    if let top = stats.topSeed, top.pickUpCount > 0 {
                        topSeedCard(top)
                    }
                }
                .padding(.vertical, 8)
                .padding(.bottom, 24)
            }
            .navigationTitle("Stats")
            .task {
                await model.loadGarden()
                await model.loadActivity()
            }
            .sheet(item: $selectedSeed) { seed in
                SeedDetailSheet(seed: seed)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private func distanceCard(_ stats: AppModel.StatsSummary) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "figure.walk.motion")
                .font(.title)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: "%.1f km", stats.distanceKm))
                    .font(.title2.bold().monospacedDigit())
                Text("wandered with Meadow open")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }

    private var activityChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Last 7 days")
                .font(.headline)

            Chart(model.activity) { day in
                BarMark(
                    x: .value("Day", day.date, unit: .day),
                    y: .value("Planted", day.planted))
                .foregroundStyle(by: .value("Kind", "Planted"))
                .position(by: .value("Kind", "Planted"))

                BarMark(
                    x: .value("Day", day.date, unit: .day),
                    y: .value("Collected", day.collected))
                .foregroundStyle(by: .value("Kind", "Collected"))
                .position(by: .value("Kind", "Collected"))
            }
            .chartForegroundStyleScale([
                "Planted": Color.accentColor,
                "Collected": Color.blue,
            ])
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                }
            }
            .frame(height: 170)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }

    private func topSeedCard(_ seed: Seed) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Your most popular seed", systemImage: "crown.fill")
                .font(.headline)
                .foregroundStyle(Color(red: 0.95, green: 0.78, blue: 0.30))
            Button {
                selectedSeed = seed
            } label: {
                SeedRowView(seed: seed)
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }
}
