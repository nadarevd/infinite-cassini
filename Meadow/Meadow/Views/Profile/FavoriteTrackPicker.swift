import SwiftUI

/// Change the song pinned to your profile.
///
/// The same search the signup step runs, without the signup scaffolding around
/// it — one catalog query, debounced, and a tap to choose. Picking plays the
/// preview, because the point of the choice is how it sounds.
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

    var body: some View {
        List {
            if let track {
                Section("Pinned") {
                    row(track, trailing: "checkmark")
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
                    ForEach(results) { result in
                        Button { choose(result) } label: {
                            row(result, trailing: "plus.circle.fill")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Song or artist")
        .searchFocused($isSearchFocused)
        .onSubmit(of: .search) { isSearchFocused = false }
        // Matches feed search: touching the results dismisses the keyboard.
        .scrollDismissesKeyboard(.immediately)
        .autocorrectionDisabled()
        .navigationTitle("On repeat")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: query) { _, value in scheduleSearch(value) }
        .onDisappear { searchTask?.cancel(); stopPreview() }
    }

    private func row(_ result: MusicTrack, trailing: String) -> some View {
        HStack(spacing: 12) {
            ArtworkView(url: result.artworkURL, size: 48, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(result.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(result.artistName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: trailing)
                .font(.system(size: 20))
                .foregroundStyle(Meadow.accent)
        }
        .contentShape(.rect)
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

    private func choose(_ result: MusicTrack) {
        stopPreview()
        track = result
        if result.previewURL != nil { model.player.play(result) }
        dismiss()
    }

    private func stopPreview() {
        if let track, model.player.isCurrent(track) { model.player.stop() }
    }
}
