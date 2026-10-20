#if DEBUG
import SwiftUI

/// The guest's own seed: empty until a song pours into it. The same real
/// marker the map plants; it carries from the song beat on.
struct OnboardingV3MySeed: View {
    var track: MusicTrack?

    var body: some View {
        MarkerView(skin: .matte, shape: .circle, state: MarkerState(), isSelected: false) {
            if let track {
                ArtworkView(url: track.artworkURL, size: MarkerGeometry.artworkRect(.circle).width, cornerRadius: 0)
            } else {
                Meadow.field.overlay {
                    Image(systemName: "plus").font(.headline).foregroundStyle(Meadow.inkSecondary)
                }
            }
        }
        .accessibilityLabel(track.map { "Your seed: \($0.title)" } ?? "Your seed, empty")
    }
}

/// The found seed on the collect beat, and once collected, the garden it
/// lands in: the Garden tab's cover grid (square covers, 2 pt gutters, three
/// across), with a few seeds already in it so it reads as a collection, and
/// the found one flying into its first cell (matched geometry) as the newest.
struct OnboardingV3FoundSeed: View {
    var seed: Seed
    var isCollected: Bool
    var thread: Namespace.ID

    /// What the guest's garden already holds in the demo.
    private static let earlier = Array(TourFixtures.seeds.dropFirst(4).prefix(5))

    var body: some View {
        if isCollected {
            VStack(alignment: .leading, spacing: Meadow.Space.m) {
                HStack(spacing: Meadow.Space.s) {
                    Text("Your garden").font(.headline)
                    Text("\(Self.earlier.count + 1) songs").font(.subheadline).foregroundStyle(Meadow.inkSecondary)
                    Spacer(minLength: 0)
                    RewardSprout().fill(Meadow.accent).frame(width: 22, height: 22)
                        .transition(.scale(0, anchor: .bottom))
                }
                .padding(.horizontal, Meadow.Space.l)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                    cover(seed.track.artworkURL).matchedGeometryEffect(id: "found", in: thread)
                    ForEach(Self.earlier) { cover($0.track.artworkURL) }
                }
                .clipShape(.rect(cornerRadius: 14))
                .padding(.horizontal, Meadow.Space.m)
            }
            .padding(.vertical, Meadow.Space.l)
            .glassEffect(.regular, in: .rect(cornerRadius: 32))
            .padding(.horizontal, Meadow.Space.s)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Your garden: \(seed.track.title) and \(Self.earlier.count) more")
        } else {
            SeedMarkerView(seed: seed)
                .scaleEffect(1.6)
                .matchedGeometryEffect(id: "found", in: thread)
                .frame(height: 120)
        }
    }

    private func cover(_ url: URL?) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { ArtworkView(url: url, size: 130, cornerRadius: 0) }
            .clipped()
    }
}

/// Beat 5: the real song search (`SongSearchModel`, the plant search's
/// field, shelves and rows) in a sheet over the map, with the detents of the
/// app's own song search: half height to browse, full height to type. The
/// guest's empty seed heads it and fills with the chosen song's cover.
struct OnboardingV3SongSheet: View {
    var chosen: MusicTrack?
    var choose: (MusicTrack) -> Void
    var onDone: () -> Void

    @Environment(AppModel.self) private var model
    @State private var provider: MusicProviderKind = .previewCatalog
    @State private var search: SongSearchModel?
    @State private var detent: PresentationDetent = .medium
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: Meadow.Space.m) {
            HStack(spacing: Meadow.Space.m) {
                OnboardingV3MySeed(track: chosen)
                    .contentTransition(.opacity)
                VStack(alignment: .leading, spacing: 2) {
                    Text(OnboardingV3Step.song.headline).font(.title3.weight(.semibold))
                    Text(chosen.map { "\($0.title) · \($0.artistName)" } ?? OnboardingV3Step.song.subline)
                        .font(.subheadline).foregroundStyle(Meadow.inkSecondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Meadow.Space.l)
            .padding(.top, Meadow.Space.l)
            OnboardingV3CTA(title: chosen == nil ? "Choose later" : "Plant this song", action: onDone)
                .padding(.horizontal, Meadow.Space.l)
            Picker("Catalog", selection: $provider) {
                Text("Song previews").tag(MusicProviderKind.previewCatalog)
                Text("Apple Music").tag(MusicProviderKind.appleMusic)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Meadow.Space.l)
            if let search {
                SearchField(prompt: "Song, artist or album", text: Bindable(search).query,
                            isFocused: $isSearchFocused, onSubmit: search.retry)
                    .padding(.horizontal, Meadow.Space.l)
                SongSearchContent(search: search, onSelect: pick) { EmptyView() }
                    .environment(\.listInset, Meadow.Space.l)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .onChange(of: isSearchFocused) { _, focused in if focused { detent = .large } }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        .interactiveDismissDisabled()
        .task(id: provider) { await start() }
        #if DEBUG
        .task { await autopilot() }
        #endif
    }

    private func pick(_ track: MusicTrack) {
        isSearchFocused = false
        search?.clear()
        detent = .medium
        choose(track)
    }

    private func start() async {
        let search = SongSearchModel(catalog: MusicCatalogFactory.catalog(for: provider),
                                     ranking: SongRanking(genrePriorities: model.settings.genrePriorities))
        self.search = search
        await search.loadShelves()
    }

    #if DEBUG
    /// The recording types a song and picks the top result.
    private func autopilot() async {
        guard Autopilot.scene == .onboardingV3, chosen == nil else { return }
        try? await Task.sleep(for: .seconds(2))
        isSearchFocused = true
        search?.query = "Dancing Queen"
        try? await Task.sleep(for: .seconds(3.5))
        if case .results(let found)? = search?.phase { pick(found.top) }
    }
    #endif
}

/// A held seed the server has not taken yet, on the Explore map: the guest's
/// own marker, dimmed, with a retry badge. A tap plants it there.
struct HeldSeedMarker: View {
    var held: OnboardingV3HeldSeed
    var retry: () -> Void

    var body: some View {
        Button(action: retry) {
            OnboardingV3MySeed(track: held.track)
                .opacity(0.6)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Meadow.onAccent)
                        .padding(5)
                        .background(Meadow.accent, in: Circle())
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Your seed, \(held.track.title), waiting to be planted")
        .accessibilityHint("Plants it here.")
    }
}
#endif
