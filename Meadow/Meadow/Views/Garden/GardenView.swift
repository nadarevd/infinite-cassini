import SwiftUI

/// Your garden: every seed you've planted and collected, as a pinchable grid
/// of covers or as the list. Export collected seeds straight into an Apple
/// Music playlist.
struct GardenView: View {
    @Environment(AppModel.self) private var model

    enum Mode: String, CaseIterable, Identifiable {
        case planted = "Planted"
        case collected = "Collected"
        var id: String { rawValue }
    }

    /// Grid or list. The grid is how the garden looks; the list is still the
    /// better way to scan titles, so it is one tap away and remembered.
    enum Layout: String { case grid, list }

    @State private var mode: Mode = .collected
    @AppStorage("garden.layout") private var layout: Layout = .grid
    @State private var filter = GardenFilter()
    @State private var showFilters = false
    /// Whether the search field has the keyboard.
    @FocusState private var isSearching: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.startPlanting) private var startPlanting

    /// The mode picker and the spacing under it, which the empty state is
    /// centred below.
    private static let pickerHeight: CGFloat = 64
    @State private var isExporting = false
    @State private var showWalkPlaylist = false
    /// Driven by the photo grid when a pinch settles, so the cover under the
    /// fingers can stay under them.
    @State private var scrollPosition = ScrollPosition()
    @State private var scrollOffset: CGFloat = 0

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
        searchAndFilterRow
            // The buttons are fixed 40pt circles; at accessibility sizes the
            // glyphs outgrew them and ran into each other.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var searchAndFilterRow: some View {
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
                    .accessibilityLabel("Clear search")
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

            Button {
                withAnimation(reduceMotion ? nil : .snappy) {
                    layout = layout == .grid ? .list : .grid
                }
            } label: {
                // Shows where a tap takes you, the way Files and Photos do.
                Image(systemName: layout == .grid ? "list.bullet" : "square.grid.3x3")
                    .font(.body.weight(.semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 40, height: 40)
                    .background(Color(.secondarySystemBackground), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(layout == .grid ? "Show as list" : "Show as grid")
        }
        .padding(.horizontal, 16)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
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
                        EmptyGardenView(mode: mode == .planted ? .planted : .collected) {
                            if mode == .planted { startPlanting() } else { model.selectedTab = .explore }
                        }
                        // Centred in what the scroll view shows below the mode
                        // picker, rather than hung under it.
                        .containerRelativeFrame(.vertical, alignment: .center) { height, _ in
                            max(height - Self.pickerHeight, 0)
                        }
                    } else if layout == .list {
                        LazyVStack(spacing: 0) {
                            ForEach(seeds) { seed in
                                Button {
                                    model.open(seed)
                                } label: {
                                    SeedRowView(seed: seed)
                                        .padding(.horizontal, 16)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    if model.offersMyMeadow {
                                        Button("Add to \(MyMeadowPlaylist.name)", systemImage: "text.badge.plus") {
                                            Task { await model.addToMyMeadow(seed.track) }
                                        }
                                    }
                                    if model.offersAppleMusicQueue(for: seed.track) {
                                        Button("Add to Apple Music Queue",
                                               systemImage: "text.line.last.and.arrowtriangle.forward") {
                                            Task { await model.addToAppleMusicQueue(seed.track) }
                                        }
                                    }
                                }
                                .id(seed.id)
                                Divider().padding(.leading, 80)
                            }
                        }
                    } else {
                        GardenPhotoGrid(seeds: seeds, open: { model.open($0) }) { distance in
                            let target = max(0, scrollOffset + distance)
                            scrollPosition.scrollTo(y: target)
                            return target - scrollOffset
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollPosition($scrollPosition)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, offset in
                scrollOffset = offset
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
            .toastSlotUnderBar()
            .navigationTitle("Garden")
            .toolbar {
                // The free, rolling counterpart to export: one playlist that
                // new finds are appended to. Shown only when there is
                // something to add, with the count, so it reads as news.
                if mode == .collected, model.offersMyMeadow, model.pendingBufferFindsCount > 0 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Task {
                                isExporting = true
                                await model.addNewFindsToBuffer()
                                isExporting = false
                            }
                        } label: {
                            Label("Add \(model.pendingBufferFindsCount) new finds to \(MyMeadowPlaylist.name)",
                                  systemImage: "text.badge.plus")
                        }
                        .badge(model.pendingBufferFindsCount)
                        .disabled(isExporting)
                    }
                }
                // Free for everyone: a walk measured in songs from your garden.
                if mode == .collected, !model.collectedSeeds.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showWalkPlaylist = true
                        } label: {
                            Label("Walk playlist", systemImage: "figure.walk")
                        }
                    }
                }
                // Export is a Meadow+ feature: members have it now, free sees
                // it (behind the paywall) only once Meadow+ is sold.
                if model.showsPaidFeatures, mode == .collected, !model.collectedSeeds.isEmpty {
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
            .sheet(isPresented: $showWalkPlaylist) {
                WalkPlaylistSheet()
            }
            #if DEBUG
            .task {
                if ProcessInfo.processInfo.environment["MEADOW_WALK_TO"] != nil {
                    try? await Task.sleep(for: .seconds(2))
                    showWalkPlaylist = true
                }
            }
            #endif
            .sheet(isPresented: $showFilters) {
                GardenFilterSheet(filter: $filter, genres: genres)
            }
        }
    }
}
