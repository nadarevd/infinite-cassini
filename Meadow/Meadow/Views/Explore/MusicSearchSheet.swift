import SwiftUI

/// Search the active music catalog for a song to plant at your location.
struct MusicSearchSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var results: [MusicTrack] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?
    @State private var trackToPlant: MusicTrack?
    /// Only ever non-empty on a catalog that knows the account, so the section
    /// appears for people it can help and is simply absent for everyone else.
    @State private var recent: [MusicTrack] = []

    var body: some View {
        NavigationStack {
            Group {
                if results.isEmpty && !recent.isEmpty && query.isEmpty {
                    List {
                        Section("Recently played") {
                            ForEach(recent) { track in
                                Button { trackToPlant = track } label: { trackRow(track) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                    .listStyle(.plain)
                } else if results.isEmpty {
                    EmptyStateView(
                        symbol: isSearching ? "waveform" : "magnifyingglass",
                        title: isSearching ? "Searching…" : "Find a song to plant",
                        message: query.isEmpty
                            ? "Search \(model.settings.provider.displayName) and leave a song here for someone to find."
                            : (isSearching ? "" : "No results for “\(query)”."))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .padding(.top, 40)
                } else {
                    List(sortedResults) { track in
                        Button {
                            trackToPlant = track
                        } label: {
                            trackRow(track)
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Plant a Seed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
            .searchable(text: $query, prompt: "Song or artist")
            .task {
                // Best effort: a shortcut that fails is a shortcut that is not
                // there, never an error over a working search field.
                recent = (try? await model.catalog.recentlyPlayed(limit: 10)) ?? []
                #if DEBUG
                if (Autopilot.scene == .plant || Autopilot.scene == .reel), !model.settings.usesMeadowServer {
                    try? await Task.sleep(for: .seconds(0.8))
                    for character in Autopilot.plantQuery {
                        query.append(character)
                        try? await Task.sleep(for: .milliseconds(65))
                    }
                    for _ in 0..<60 {
                        try? await Task.sleep(for: .milliseconds(100))
                        guard !Task.isCancelled else { return }
                        if !isSearching && !sortedResults.isEmpty { break }
                    }
                    try? await Task.sleep(for: .seconds(0.5))
                    trackToPlant = sortedResults.first { $0.artistName.localizedCaseInsensitiveContains("Dua Lipa") }
                        ?? sortedResults.first
                }
                #endif
            }
            .onChange(of: query) { _, newValue in
                searchTask?.cancel()
                guard newValue.trimmingCharacters(in: .whitespaces).count >= 2 else {
                    results = []
                    return
                }
                searchTask = Task {
                    try? await Task.sleep(for: .milliseconds(350)) // debounce
                    guard !Task.isCancelled else { return }
                    await runSearch(newValue)
                }
            }
            .navigationDestination(item: $trackToPlant) { track in
                DropSeedSheet(track: track) {
                    dismiss()
                }
            }
        }
    }

    /// Results nudged toward the user's genre priorities.
    private var sortedResults: [MusicTrack] {
        guard !model.settings.genrePriorities.isEmpty else { return results }
        return results.sorted { a, b in
            let pa = a.genre.flatMap { model.settings.genrePriorities.firstIndex(of: $0) } ?? .max
            let pb = b.genre.flatMap { model.settings.genrePriorities.firstIndex(of: $0) } ?? .max
            return pa < pb
        }
    }

    private func runSearch(_ term: String) async {
        isSearching = true
        defer { isSearching = false }
        do {
            results = try await model.catalog.search(term, limit: 20)
        } catch {
            model.toasts.error(error.localizedDescription)
        }
    }

    private func trackRow(_ track: MusicTrack) -> some View {
        HStack(spacing: 12) {
            ArtworkView(url: track.artworkURL, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(track.artistName)
                    if let genre = track.genre {
                        Text("· \(genre)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            Spacer()
            if track.previewURL != nil {
                Button {
                    model.player.toggle(track)
                } label: {
                    Image(systemName: model.player.isCurrent(track) && model.player.isPlaying
                          ? "pause.circle.fill" : "play.circle")
                        .font(.title2)
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
