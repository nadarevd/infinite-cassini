import SwiftUI
import MapKit

/// Your garden: every seed you've planted and collected, on a map and in a
/// list. Export collected seeds straight into an Apple Music playlist.
struct GardenView: View {
    @Environment(AppModel.self) private var model

    enum Mode: String, CaseIterable, Identifiable {
        case planted = "Planted"
        case collected = "Collected"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .collected
    @State private var filter = GardenFilter()
    @State private var showFilters = false
    @State private var selectedSeed: Seed?
    @State private var isExporting = false

    /// Everything in this half of the garden, before narrowing.
    private var allSeeds: [Seed] {
        mode == .planted ? model.plantedSeeds : model.collectedSeeds
    }

    private var seeds: [Seed] { filter.apply(to: allSeeds) }

    private var genres: [String] {
        Set(allSeeds.compactMap(\.track.genre)).sorted()
    }

    /// Search and the filter button share a row: on a list you scroll, the way
    /// to narrow it should not itself need finding.
    private var searchAndFilter: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Song, artist or album", text: $filter.search)
                    .autocorrectionDisabled()
                if !filter.search.isEmpty {
                    Button {
                        filter.search = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemBackground), in: Capsule())

            Button {
                showFilters = true
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.body.weight(.semibold))
                    .frame(width: 40, height: 40)
                    .background(filter.activeCount > 0
                                ? AnyShapeStyle(Color.accentColor.opacity(0.18))
                                : AnyShapeStyle(Color(.secondarySystemBackground)),
                                in: Circle())
                    .overlay(alignment: .topTrailing) {
                        if filter.activeCount > 0 {
                            Text("\(filter.activeCount)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Color.accentColor, in: Capsule())
                                .offset(x: 4, y: -2)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(filter.activeCount > 0
                ? "Filters, \(filter.activeCount) active" : "Filter garden")
        }
        .padding(.horizontal, 16)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    gardenMap

                    Picker("Garden mode", selection: $mode) {
                        ForEach(Mode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)

                    if !allSeeds.isEmpty { searchAndFilter }

                    if seeds.isEmpty && filter.isNarrowing {
                        EmptyStateView(
                            symbol: "line.3.horizontal.decrease.circle",
                            title: "Nothing matches",
                            message: "No seeds here fit those filters.")
                        Button("Clear filters") { withAnimation { filter.clear() } }
                            .font(.subheadline.weight(.semibold))
                    } else if seeds.isEmpty {
                        EmptyStateView(
                            symbol: mode == .planted ? "leaf" : "basket",
                            title: mode == .planted ? "Nothing planted yet" : "Nothing collected yet",
                            message: mode == .planted
                                ? "Plant a seed from the Explore map and it will grow here."
                                : "Walk within \(Int(GameRules.collectRadius))m of a seed to collect it.")
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(seeds) { seed in
                                Button {
                                    selectedSeed = seed
                                } label: {
                                    SeedRowView(seed: seed)
                                        .padding(.horizontal, 16)
                                }
                                .buttonStyle(.plain)
                                Divider().padding(.leading, 80)
                            }
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .navigationTitle("Garden")
            .toolbar {
                if mode == .collected && !model.collectedSeeds.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task {
                                isExporting = true
                                await model.exportCollectedToPlaylist()
                                isExporting = false
                            }
                        } label: {
                            Label("Export playlist", systemImage: "music.note.list")
                        }
                        .disabled(isExporting)
                    }
                }
            }
            .refreshable {
                await model.loadGarden()
            }
            .task {
                await model.loadGarden()
            }
            .sheet(item: $selectedSeed) { seed in
                SeedDetailSheet(seed: seed)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showFilters) {
                GardenFilterSheet(filter: $filter, genres: genres)
            }
        }
    }

    @ViewBuilder
    private var gardenMap: some View {
        if !seeds.isEmpty {
            Map(initialPosition: .automatic) {
                ForEach(seeds) { seed in
                    Annotation("", coordinate: seed.coordinate, anchor: .bottom) {
                        SeedMarkerView(seed: seed)
                            .scaleEffect(0.8)
                            .onTapGesture { selectedSeed = seed }
                    }
                    .annotationTitles(.hidden)
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .frame(height: 230)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 16)
            .id(mode) // rebuild camera when switching modes
        }
    }
}
