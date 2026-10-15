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

/// The found seed on the collect beat, and once collected, the garden tray
/// it flies into (matched geometry), with the collect's reward sprout.
struct OnboardingV3FoundSeed: View {
    var seed: Seed
    var isCollected: Bool
    var thread: Namespace.ID

    var body: some View {
        if isCollected {
            HStack(spacing: Meadow.Space.m) {
                ArtworkView(url: seed.track.artworkURL, size: 44, cornerRadius: 10)
                    .matchedGeometryEffect(id: "found", in: thread)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your garden").font(.subheadline.weight(.semibold))
                    Text(seed.track.title).font(.footnote).foregroundStyle(Meadow.inkSecondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                RewardSprout().fill(Meadow.accent).frame(width: 22, height: 22)
                    .transition(.scale(0, anchor: .bottom))
            }
            .padding(Meadow.Space.m)
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
            .padding(.horizontal, Meadow.margin)
        } else {
            SeedMarkerView(seed: seed)
                .scaleEffect(1.6)
                .matchedGeometryEffect(id: "found", in: thread)
                .frame(height: 120)
        }
    }
}

/// Beat 5: the real song search (`SongSearchModel`, the plant search's
/// shelves and rows) under the guest's empty seed, with the catalog as a
/// quiet toggle. Apple Music asks for its permission on its first search,
/// so only when somebody switches to it.
struct OnboardingV3SongStep<Seed: View>: View {
    var chosen: MusicTrack?
    var choose: (MusicTrack) -> Void
    @ViewBuilder var seed: () -> Seed

    @Environment(AppModel.self) private var model
    @State private var provider: MusicProviderKind = .previewCatalog
    @State private var search: SongSearchModel?
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(spacing: Meadow.Space.m) {
            seed().scaleEffect(1.2).padding(.top, Meadow.Space.s)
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
                    .scrollDismissesKeyboard(.immediately)
            }
        }
        .padding(.vertical, Meadow.Space.m)
        .frame(maxHeight: 460)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .padding(.horizontal, Meadow.Space.m)
        .task(id: provider) { await start() }
        #if DEBUG
        .task { await autopilot() }
        #endif
    }

    private func pick(_ track: MusicTrack) {
        isSearchFocused = false
        search?.clear()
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
