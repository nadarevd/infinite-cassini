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
    @State private var selectedSeed: Seed?
    @State private var isExporting = false

    private var seeds: [Seed] {
        mode == .planted ? model.plantedSeeds : model.collectedSeeds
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

                    if seeds.isEmpty {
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
