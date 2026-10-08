import SwiftUI

/// Find a song to plant where you are standing.
///
/// The entry point the tab bar presents. It owns only navigation: building the
/// search model from the active catalog, and pushing the confirm step once a
/// song is chosen. Everything on screen lives in `SongSearchScreen`.
struct SongSearchSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var search: SongSearchModel?
    @State private var trackToPlant: MusicTrack?

    var body: some View {
        NavigationStack {
            Group {
                if let search {
                    SongSearchScreen(
                        search: search,
                        plantingPlace: model.placeChain.first?.name,
                        onClose: { dismiss() },
                        onSelect: { trackToPlant = $0 })
                } else {
                    Color.clear
                }
            }
            .navigationDestination(item: $trackToPlant) { track in
                DropSeedSheet(track: track) { dismiss() }
            }
        }
        .task { await start() }
    }

    private func start() async {
        let search = SongSearchModel(
            catalog: model.catalog,
            ranking: SongRanking(genrePriorities: model.settings.genrePriorities))
        self.search = search
        await search.loadShelves()
        #if DEBUG
        if let pick = await SongSearchAutopilot.run(search, usesMeadowServer: model.settings.usesMeadowServer) {
            trackToPlant = pick
        }
        #endif
    }
}

/// The sheet's one screen: header, search field, and whatever the current
/// phase shows beneath them.
private struct SongSearchScreen: View {
    @Bindable var search: SongSearchModel
    /// The finest place you are standing in, named so you know where the seed
    /// will land before you choose it. Nil until a fix has been resolved.
    var plantingPlace: String?
    var onClose: () -> Void
    var onSelect: (MusicTrack) -> Void

    @Environment(AppModel.self) private var model
    @FocusState private var isSearchFocused: Bool

    // The field sits in a plain stack above the content, never in a
    // `safeAreaInset` of it. The content swaps views as the phase changes, and
    // an inset hosted by a view that swaps is rebuilt with it, taking the
    // field's focus, and the keyboard, along on every keystroke that changed
    // the phase.
    var body: some View {
        VStack(spacing: 0) {
            SearchField(
                prompt: "Song, artist or album",
                text: $search.query,
                isFocused: $isSearchFocused,
                onSubmit: search.retry)
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 4)

            SongSearchContent(search: search, onSelect: onSelect)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        // Matches feed search: touching the results dismisses the keyboard.
        .scrollDismissesKeyboard(.immediately)
        // So does starting a preview from a row.
        .onChange(of: model.player.nowPlaying?.id) { isSearchFocused = false }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close", systemImage: "xmark", action: onClose)
            }
            ToolbarItem(placement: .principal) {
                SheetTitle(title: "Plant a seed", subtitle: plantingPlace)
            }
        }
    }
}
