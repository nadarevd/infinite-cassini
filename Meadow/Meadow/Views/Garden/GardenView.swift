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
    /// The garden map's camera, held here rather than left to `initialPosition`
    /// so switching modes can *move* the map. It used to be re-framed by giving
    /// the map a new `.id`, which threw away the whole `MKMapView` and built
    /// another one to accomplish what a camera assignment does.
    @State private var camera: MapCameraPosition = .automatic
    @State private var filter = GardenFilter()
    @State private var showFilters = false
    /// Whether the search field has the keyboard. Used to tell a burst of
    /// changes (typing) from a single deliberate one (a mode switch, the
    /// filter sheet, a refresh), which is the only thing worth waiting out.
    @FocusState private var isSearching: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExporting = false

    /// Everything in this half of the garden, before narrowing.
    private var allSeeds: [Seed] {
        mode == .planted ? model.plantedSeeds : model.collectedSeeds
    }

    private var seeds: [Seed] { filter.apply(to: allSeeds) }

    /// What the map is framing, by identity and unordered.
    ///
    /// A `Set` on purpose: re-sorting the list moves no pins, so it must not
    /// move the camera, and a pickup count ticking over on a seed that never
    /// left is not news to a map either. Only seeds actually arriving or
    /// leaving the frame should cost a re-frame.
    private var framedSeedIDs: Set<Seed.ID> { Set(seeds.map(\.id)) }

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
                    .focused($isSearching)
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
            ScrollViewReader { proxy in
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
                                    model.open(seed)
                                } label: {
                                    SeedRowView(seed: seed)
                                        .padding(.horizontal, 16)
                                }
                                .buttonStyle(.plain)
                                .id(seed.id)
                                Divider().padding(.leading, 80)
                            }
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            #if DEBUG
            .task(id: model.selectedTab) {
                guard Autopilot.scene == .reel, model.selectedTab == .garden,
                      !model.settings.usesMeadowServer else { return }
                try? await Task.sleep(for: .seconds(0.8))
                guard !Task.isCancelled, let last = seeds.last else { return }
                withAnimation(.smooth(duration: 0.85)) { proxy.scrollTo(last.id, anchor: .bottom) }
                Autopilot.mark("gardenScroll")
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, let first = seeds.first else { return }
                withAnimation(.smooth(duration: 0.7)) { proxy.scrollTo(first.id, anchor: .center) }
            }
            #endif
            }
            .navigationTitle("Garden")
            .toolbar {
                // The free, rolling counterpart to export: one playlist that
                // new finds are appended to. Shown only when there is
                // something to add, with the count, so it reads as news.
                if mode == .collected, model.pendingBufferFindsCount > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Task {
                                isExporting = true
                                await model.addNewFindsToBuffer()
                                isExporting = false
                            }
                        } label: {
                            Label("Add \(model.pendingBufferFindsCount) new finds to \(AppModel.bufferPlaylistName)",
                                  systemImage: "text.badge.plus")
                        }
                        .badge(model.pendingBufferFindsCount)
                        .disabled(isExporting)
                    }
                }
                // Export is a paid feature and is not in the beta. Removed
                // rather than gated: the free build previously showed this
                // button with no entitlement check at all, so a free user
                // could take a paid feature from this screen.
                if BetaMode.showsPaidFeatures, mode == .collected, !model.collectedSeeds.isEmpty {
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
            // Frame whatever is on the map now, wherever the person had panned
            // to — after switching modes, after narrowing with the search field
            // or the filter sheet, and after a refresh brings in a seed that
            // would otherwise sit off-screen. Watching the seeds rather than
            // `mode` and `filter` separately means the trigger is the thing it
            // is actually about: the pins changed, so re-fit them.
            //
            // Typing narrows the set on every keystroke, and a camera chasing
            // each letter is unreadable — so that one case waits for the
            // typing to settle. Everything else is a single deliberate act and
            // lands at once; a map lagging behind the segmented picker would
            // read as the app being slow.
            //
            // Outside `gardenMap`'s `if` on purpose: an empty mode hides the
            // map, and the camera still has to be right when it comes back.
            .onChange(of: framedSeedIDs,
                      debouncedBy: isSearching ? .milliseconds(350) : .zero) {
                // A camera flying across a map is exactly the large, sustained
                // motion Reduce Motion is asked to suppress — so it cuts.
                withAnimation(reduceMotion ? nil : .easeInOut) { camera = .automatic }
            }
            .sheet(isPresented: $showFilters) {
                GardenFilterSheet(filter: $filter, genres: genres)
            }
        }
    }

    @ViewBuilder
    private var gardenMap: some View {
        if !seeds.isEmpty {
            Map(position: $camera) {
                ForEach(seeds) { seed in
                    Annotation("", coordinate: seed.coordinate, anchor: .bottom) {
                        SeedMarkerView(seed: seed)
                            .scaleEffect(0.8)
                            .onTapGesture { model.open(seed) }
                    }
                    .annotationTitles(.hidden)
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .frame(height: 230)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 16)
        }
    }
}
