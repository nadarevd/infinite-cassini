import SwiftUI

/// Change the song pinned to your profile (Figma `Profile / On Repeat
/// picker`, 777:890). The same search the signup step runs: one catalog
/// query, debounced. Tapping a song pins it; Play previews without changing
/// the pick; Done keeps it.
struct FavoriteTrackPicker: View {
    @Binding var track: MusicTrack?

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var results: [MusicTrack] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?
    @State private var failure: String?
    @FocusState private var isSearchFocused: Bool

    /// The pick in this sheet; written back to `track` on Done.
    @State private var picked: MusicTrack?
    @State private var hasLoaded = false

    var body: some View {
        NavigationStack {
            List {
                if let picked {
                    Section("Pinned") {
                        row(picked, isPinned: true)
                    }
                }

                Section {
                    if let failure {
                        Text(failure)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if results.isEmpty {
                        Text(query.trimmingCharacters(in: .whitespaces).count < 2
                             ? "The one you'd want a stranger to hear first."
                             : (isSearching ? "Searching…" : "Nothing for “\(query)”."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(results.filter { $0.id != picked?.id }) { result in
                            row(result, isPinned: false)
                        }
                    }
                } header: {
                    if !results.isEmpty { Text("Results") }
                } footer: {
                    Text("Tap a song to pin it. Play previews it without changing your pick.")
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Song or artist")
            .searchFocused($isSearchFocused)
            .onSubmit(of: .search) { isSearchFocused = false }
            // Matches feed search: touching the results dismisses the keyboard.
            .scrollDismissesKeyboard(.immediately)
            .autocorrectionDisabled()
            .navigationTitle("On Repeat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        track = picked
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .tint(Meadow.settingsTile)
                }
            }
            .onAppear {
                guard !hasLoaded else { return }
                hasLoaded = true
                picked = track
            }
            .onChange(of: query) { _, value in scheduleSearch(value) }
            .onDisappear { searchTask?.cancel(); stopPreview() }
        }
    }

    /// Tapping the row pins the song; the play button only previews it.
    private func row(_ result: MusicTrack, isPinned: Bool) -> some View {
        HStack(spacing: 12) {
            Button { picked = result } label: {
                HStack(spacing: 12) {
                    ArtworkView(url: result.artworkURL, size: 48, cornerRadius: 8)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(result.title)
                            .foregroundStyle(Meadow.ink)
                            .lineLimit(2)
                        Text(result.artistName)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(result.title), \(result.artistName)")
            .accessibilityAddTraits(isPinned ? .isSelected : [])
            .accessibilityHint(isPinned ? "" : "Pins it")

            if isPinned {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Meadow.settingsTile)
                    .accessibilityHidden(true)
            } else if result.previewURL != nil {
                Button { togglePreview(result) } label: {
                    Image(systemName: model.player.isCurrent(result) && model.player.isPlaying
                          ? "stop.circle" : "play.circle")
                        .font(.system(size: 22))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.player.isCurrent(result) ? "Stop preview" : "Play preview")
            }
        }
    }

    private func togglePreview(_ result: MusicTrack) {
        if model.player.isCurrent(result) && model.player.isPlaying {
            model.player.stop()
        } else {
            model.player.play(result)
        }
    }

    /// Debounced, so typing a title does not fire a request per keystroke.
    private func scheduleSearch(_ value: String) {
        searchTask?.cancel()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            isSearching = false
            failure = nil
            return
        }
        isSearching = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            do {
                let found = try await model.catalog.search(trimmed, limit: 20)
                guard !Task.isCancelled else { return }
                results = found
                failure = nil
            } catch {
                guard !Task.isCancelled else { return }
                results = []
                failure = "Couldn't reach the catalog. Try again."
            }
            isSearching = false
        }
    }

    private func stopPreview() {
        if let current = model.player.nowPlaying, results.contains(where: { $0.id == current.id })
            || current.id == picked?.id {
            model.player.stop()
        }
    }
}
